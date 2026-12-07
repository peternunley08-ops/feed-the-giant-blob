"""Shared Blender helpers for Roblox-ready squash-and-stretch rigs.

Roblox animations only move and rotate bones; they never scale them. So every "scale" in a
clip here is done by moving bones that the mesh is skinned to:

- Squish: a soft round shape. A Core bone sits at its centre and six bones sit on its surface
  (Right/Left/Up/Down/Back/Front). Each vertex is weighted to the surface bones by the squared
  components of its direction from the centre (at most 3 bones, weights sum to 1). Moving the
  six bones in or out squashes and stretches the shape.
- Stretch: a Low and a High bone. Vertices are weighted linearly by height between them, so
  moving them apart or together scales the shape exactly in height (blinks, mouth opening).
- Joint: a plain bone (root, pivot, rigid piece).

A part "follows" a Squish by taking the weights of its centre point, so eyes, cheeks and hats
ride along with the body surface as it squashes, without extra bones.

Clips are written as element channels (scale / loc / rot per element on a few key frames),
interpolated in Python and baked onto every frame as bone location and rotation keys only.

Axes: Roblox (x, y up, z back) maps to Blender (x, -z, y). Every bone points straight up with
roll 0, so a pose bone's local axes equal Roblox's: X = x, Y = up, Z = z. All channel tuples
below are in that (x, up, z) order.
"""

from __future__ import annotations

import logging
import math
from collections.abc import Callable, Iterable
from dataclasses import dataclass
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

log = logging.getLogger("rigkit")

REPO = Path(__file__).resolve().parents[2]
FPS = 30

Vec3 = tuple[float, float, float]
Pose = dict[str, dict[str, Vec3]]  # element -> channel ("scale" | "loc" | "rot") -> (x, up, z)

REST: dict[str, Vec3] = {"scale": (1.0, 1.0, 1.0), "loc": (0.0, 0.0, 0.0), "rot": (0.0, 0.0, 0.0)}
# Surface bone suffix -> (axis, sign) in local (x, up, z).
DIRS: dict[str, tuple[int, int]] = {
    "Right": (0, 1),
    "Left": (0, -1),
    "Up": (1, 1),
    "Down": (1, -1),
    "Back": (2, 1),
    "Front": (2, -1),
}

# Roblox -> Blender basis change (det +1, so no mirroring).
RBX_TO_BL = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def rbx(p: Iterable[float], ground: float = 0.0) -> Vector:
    """A Roblox point to Blender, with Roblox height `ground` landing on Blender z = 0."""
    x, y, z = p
    return Vector((x, -z, y - ground))


def to_local(d: Vector) -> Vector:
    """A Blender world offset to bone-local (x, up, z)."""
    return Vector((d.x, d.z, -d.y))


def angles(rx: float, ry: float, rz: float) -> Matrix:
    """Roblox CFrame.Angles(rx, ry, rz) (radians) as a 3x3 matrix in Roblox axes."""
    return (
        Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z")
    )


# --- elements ------------------------------------------------------------------------------


@dataclass(frozen=True)
class Joint:
    name: str
    head: Vector  # Blender world
    parent: str | None
    follow: "Squish | None" = None


@dataclass(frozen=True)
class Squish:
    name: str
    head: Vector  # centre, Blender world
    radii: Vec3  # local (x, up, z)
    parent: str | None
    follow: "Squish | None" = None
    grounded: bool = False  # scale about the bottom (stays on the floor) instead of the centre


@dataclass(frozen=True)
class Stretch:
    name: str
    head: Vector  # centre, Blender world
    half: float  # half height
    parent: str | None
    follow: "Squish | None" = None


Element = Joint | Squish | Stretch


def squish_weights(sq: Squish, point: Vector) -> dict[str, float]:
    o = to_local(point - sq.head)
    n = Vector((o.x / sq.radii[0], o.y / sq.radii[1], o.z / sq.radii[2]))
    if n.length < 1e-6:
        return {sq.name: 1.0}
    n.normalize()
    weights: dict[str, float] = {}
    for suffix, (axis, sign) in DIRS.items():
        c = n[axis] * sign
        if c > 1e-3:
            weights[sq.name + suffix] = c * c
    total = sum(weights.values())
    return {bone: w / total for bone, w in weights.items()}


def squish_shift(sq: Squish, scale: Vec3, point: Vector) -> Vector:
    """How far `point` on/near `sq` moves (local axes) when `sq` is squashed to `scale`."""
    moves = surface_moves(sq, scale)
    out = Vector((0.0, 0.0, 0.0))
    for bone, w in squish_weights(sq, point).items():
        out += w * moves.get(bone, Vector((0.0, 0.0, 0.0)))
    return out


def surface_moves(sq: Squish, scale: Vec3) -> dict[str, Vector]:
    moves: dict[str, Vector] = {}
    for suffix, (axis, sign) in DIRS.items():
        v = Vector((0.0, 0.0, 0.0))
        v[axis] = sign * sq.radii[axis] * (scale[axis] - 1.0)
        moves[sq.name + suffix] = v
    return moves


class Rig:
    def __init__(self, name: str, elements: list[Element]):
        self.name = name
        self.elements = elements
        self.by_name = {e.name: e for e in elements}
        if len(self.by_name) != len(elements):
            raise ValueError(f"{name}: duplicate element names")
        self.arm: bpy.types.Object | None = None

    # -- bones --
    def bone_specs(self) -> list[tuple[str, str | None, Vector, float]]:
        specs: list[tuple[str, str | None, Vector, float]] = []
        for e in self.elements:
            if isinstance(e, Joint):
                specs.append((e.name, e.parent, e.head, 1.0))
            elif isinstance(e, Squish):
                specs.append((e.name, e.parent, e.head, max(e.radii) * 0.5))
                for suffix, (axis, sign) in DIRS.items():
                    local = Vector((0.0, 0.0, 0.0))
                    local[axis] = sign * e.radii[axis]
                    world = Vector((local.x, -local.z, local.y))
                    specs.append((e.name + suffix, e.name, e.head + world, max(e.radii) * 0.2))
            else:
                specs.append((e.name, e.parent, e.head, e.half))
                for suffix, sign in (("Low", -1), ("High", 1)):
                    specs.append(
                        (e.name + suffix, e.name, e.head + Vector((0, 0, sign * e.half)), e.half * 0.4)
                    )
        return specs

    def build_armature(self) -> bpy.types.Object:
        data = bpy.data.armatures.new(self.name)
        arm = bpy.data.objects.new(self.name, data)
        bpy.context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="EDIT")
        for bone_name, parent, head, length in self.bone_specs():
            bone = data.edit_bones.new(bone_name)
            bone.head = head
            bone.tail = head + Vector((0.0, 0.0, max(length, 0.05)))
            bone.roll = 0.0
            if parent:
                bone.parent = data.edit_bones[parent]
                bone.use_connect = False
        bpy.ops.object.mode_set(mode="OBJECT")
        for pb in arm.pose.bones:
            pb.rotation_mode = "XYZ"
        self.arm = arm
        return arm

    # -- skinning --
    def skin(self, obj: bpy.types.Object, element: str, follow_point: Vector | None = None) -> None:
        """Weight every vertex of `obj` (mesh coords = world coords) to `element`'s bones.

        With `follow_point`, every vertex gets the weights of that point instead, so the part
        moves as one piece with the element's surface.
        """
        if self.arm is None:
            raise RuntimeError("build_armature first")
        e = self.by_name[element]
        per_vertex: list[dict[str, float]] = []
        for v in obj.data.vertices:
            p = follow_point if follow_point is not None else v.co
            if isinstance(e, Squish):
                per_vertex.append(squish_weights(e, p))
            elif isinstance(e, Stretch):
                t = min(1.0, max(0.0, (p.z - (e.head.z - e.half)) / (2 * e.half)))
                per_vertex.append({e.name + "Low": 1.0 - t, e.name + "High": t})
            else:
                per_vertex.append({e.name: 1.0})
        groups: dict[str, bpy.types.VertexGroup] = {}
        for index, weights in enumerate(per_vertex):
            for bone, w in weights.items():
                if w <= 0:
                    continue
                group = groups.get(bone) or obj.vertex_groups.new(name=bone)
                groups[bone] = group
                group.add([index], w, "REPLACE")
        obj.parent = self.arm
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = self.arm

    # -- posing --
    def solve(self, pose: Pose) -> dict[str, tuple[Vector, Vector]]:
        """Element channels -> bone (location, rotation in degrees), both local (x, up, z)."""
        out: dict[str, tuple[Vector, Vector]] = {}
        for e in self.elements:
            ch = pose.get(e.name, {})
            scale = ch.get("scale", REST["scale"])
            base = Vector(ch.get("loc", REST["loc"]))
            rot = Vector(ch.get("rot", REST["rot"]))
            if e.follow is not None:
                parent_scale = pose.get(e.follow.name, {}).get("scale", REST["scale"])
                base += squish_shift(e.follow, parent_scale, e.head)
            if isinstance(e, Squish):
                if e.grounded:
                    base += Vector((0.0, e.radii[1] * (scale[1] - 1.0), 0.0))
                out[e.name] = (base, rot)
                for bone, move in surface_moves(e, scale).items():
                    out[bone] = (move, Vector((0.0, 0.0, 0.0)))
            elif isinstance(e, Stretch):
                out[e.name] = (base, rot)
                d = e.half * (scale[1] - 1.0)
                out[e.name + "Low"] = (Vector((0.0, -d, 0.0)), Vector((0.0, 0.0, 0.0)))
                out[e.name + "High"] = (Vector((0.0, d, 0.0)), Vector((0.0, 0.0, 0.0)))
            else:
                out[e.name] = (base, rot)
        return out

    def bake(self, name: str, length: int, pose_at: Callable[[int], Pose]) -> bpy.types.Action:
        """Key every bone's location and rotation on frames 1..length (linear between frames)."""
        arm = self.arm
        if arm is None:
            raise RuntimeError("build_armature first")
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        arm.animation_data_create()
        arm.animation_data.action = action
        for frame in range(1, length + 1):
            for bone, (loc, rot) in self.solve(pose_at(frame)).items():
                pb = arm.pose.bones[bone]
                pb.location = loc
                pb.rotation_euler = [math.radians(a) for a in rot]
                pb.keyframe_insert("location", frame=frame)
                pb.keyframe_insert("rotation_euler", frame=frame)
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"
        action.frame_range = (1, length)
        log.info("Baked %s (%d frames, %.2fs)", name, length, (length - 1) / FPS)
        return action

    def bake_keys(self, name: str, length: int, keys: dict[int, Pose]) -> bpy.types.Action:
        """Bake from sparse key poses; every channel used is at rest on frame 1 and `length`
        unless a key on that frame says otherwise."""
        tracks: dict[tuple[str, str], dict[int, Vec3]] = {}
        for frame, pose in keys.items():
            if not 1 <= frame <= length:
                raise ValueError(f"{name}: key {frame} outside 1..{length}")
            for element, channels in pose.items():
                if element not in self.by_name:
                    raise ValueError(f"{name}: unknown element {element!r}")
                for channel, value in channels.items():
                    if channel not in REST:
                        raise ValueError(f"{name}: unknown channel {channel!r}")
                    track = tracks.setdefault((element, channel), {1: REST[channel], length: REST[channel]})
                    track[frame] = value

        def pose_at(frame: int) -> Pose:
            pose: Pose = {}
            for (element, channel), track in tracks.items():
                pose.setdefault(element, {})[channel] = interpolate(track, frame)
            return pose

        return self.bake(name, length, pose_at)


def interpolate(track: dict[int, Vec3], frame: float) -> Vec3:
    """Cubic Hermite through the keys with clamped tangents (flat at peaks, no overshoot past a
    held value), like Blender's auto-clamped handles."""
    xs = sorted(track)
    if frame <= xs[0]:
        return track[xs[0]]
    if frame >= xs[-1]:
        return track[xs[-1]]
    i = max(k for k in range(len(xs) - 1) if xs[k] <= frame)
    x0, x1 = xs[i], xs[i + 1]
    out = []
    for axis in range(3):
        ys = [track[x][axis] for x in xs]

        def tangent(k: int) -> float:
            if k == 0 or k == len(xs) - 1:
                return 0.0
            if (ys[k] - ys[k - 1]) * (ys[k + 1] - ys[k]) <= 0:
                return 0.0
            return (ys[k + 1] - ys[k - 1]) / (xs[k + 1] - xs[k - 1])

        h = x1 - x0
        t = (frame - x0) / h
        h00, h10 = 2 * t**3 - 3 * t**2 + 1, t**3 - 2 * t**2 + t
        h01, h11 = -2 * t**3 + 3 * t**2, t**3 - t**2
        out.append(h00 * ys[i] + h10 * h * tangent(i) + h01 * ys[i + 1] + h11 * h * tangent(i + 1))
    return (out[0], out[1], out[2])


def merge(*poses: Pose) -> Pose:
    out: Pose = {}
    for pose in poses:
        for element, channels in pose.items():
            out.setdefault(element, {}).update(channels)
    return out


def scl(up: float, side: float | None = None) -> Vec3:
    """Squash/stretch: stretching up thins the sides unless `side` is given."""
    s = side if side is not None else 1.0 / math.sqrt(up)
    return (s, up, s)


# --- scene, meshes, materials -------------------------------------------------------------


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def material(name: str, rgb: Vec3, neon: bool = False, transparency: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    rgba = (*rgb, 1.0)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.35
    if neon:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = 2.0
    if transparency > 0:
        bsdf.inputs["Alpha"].default_value = 1.0 - transparency
    mat.diffuse_color = rgba
    return mat


def shape(
    name: str,
    kind: str,
    size: Vec3,
    center: Vec3,
    color: Vec3,
    ground: float = 0.0,
    turn: Matrix | None = None,
    neon: bool = False,
    transparency: float = 0.0,
    segments: int = 32,
) -> bpy.types.Object:
    """A Roblox-style part as a Blender mesh whose vertex coords are Blender world coords.

    kind: "ball" (sphere of the smallest side), "ellipsoid" (Sphere SpecialMesh: fills the
    box), "block", or "cylinder" (axis along the part's X, diameter = smallest of Y/Z).
    `center` and `size` are Roblox studs; `turn` is a Roblox-axes rotation of the part.
    """
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    sx, sy, sz = size
    pre = Matrix.Identity(4)
    if kind in ("ball", "ellipsoid"):
        bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=segments // 2, radius=1.0)
        half = (min(size) / 2,) * 3 if kind == "ball" else (sx / 2, sy / 2, sz / 2)
    elif kind == "block":
        bmesh.ops.create_cube(bm, size=2.0)
        half = (sx / 2, sy / 2, sz / 2)
    elif kind == "cylinder":
        bmesh.ops.create_cone(
            bm, cap_ends=True, segments=segments, radius1=1.0, radius2=1.0, depth=2.0
        )
        pre = Matrix.Rotation(math.pi / 2, 4, "Y")  # Blender cylinder axis Z -> part X
        r = min(sy, sz) / 2
        half = (sx / 2, r, r)
    else:
        raise ValueError(f"{name}: unknown shape {kind!r}")
    local = Matrix.Diagonal((*half, 1.0)) @ pre
    rot = (turn or Matrix.Identity(3)).to_4x4()
    to_bl = RBX_TO_BL.to_4x4()
    world = to_bl @ Matrix.Translation(Vector(center) - Vector((0, ground, 0))) @ rot @ local
    bm.transform(world)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = kind in ("ball", "ellipsoid")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material(name, color, neon, transparency))
    return obj


# --- checks, export, render ---------------------------------------------------------------


def fcurves(action: bpy.types.Action):
    """Blender 4.4+ keeps curves in layered channelbags; older versions on action.fcurves."""
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves


def self_check(
    rig: Rig, meshes: list[bpy.types.Object], clips: dict[str, int], loops: Iterable[str] = ()
) -> None:
    """Roblox import rules: <=4 bone influences per vertex summing to 1, only location and
    rotation keys, exact frame ranges; `loops` must end where they start."""
    bones = {b.name for b in rig.arm.data.bones}
    for obj in meshes:
        names = {g.index: g.name for g in obj.vertex_groups}
        if not set(names.values()) <= bones:
            raise AssertionError(f"{obj.name}: vertex groups {set(names.values()) - bones} are not bones")
        for v in obj.data.vertices:
            ws = [g.weight for g in v.groups if g.weight > 0]
            if not 1 <= len(ws) <= 4 or abs(sum(ws) - 1.0) > 1e-4:
                raise AssertionError(f"{obj.name}: vertex {v.index} has weights {ws}")
    for name, length in clips.items():
        action = bpy.data.actions[name]
        rng = tuple(round(x) for x in action.frame_range)
        if rng != (1, length):
            raise AssertionError(f"{name}: frame range {rng} != (1, {length})")
        for fc in fcurves(action):
            if not fc.data_path.endswith(("location", "rotation_euler")):
                raise AssertionError(f"{name}: Roblox cannot play {fc.data_path}")
            if name in loops and abs(fc.evaluate(1) - fc.evaluate(length)) > 1e-5:
                raise AssertionError(f"{name} does not loop on {fc.data_path}")
    log.info(
        "Self-check passed: %d meshes, %d bones, %d clips", len(meshes), len(bones), len(clips)
    )


def set_action(arm: bpy.types.Object, name: str) -> int:
    action = bpy.data.actions[name]
    arm.animation_data.action = action
    if hasattr(action, "slots") and action.slots:
        arm.animation_data.action_slot = action.slots[0]
    start, end = (round(x) for x in action.frame_range)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = start, end
    scene.frame_set(start)
    return end


def rest_pose(arm: bpy.types.Object) -> None:
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location, pb.rotation_euler, pb.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)


def export_fbx(arm: bpy.types.Object, meshes: list[bpy.types.Object], path: Path, animated: bool) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in (arm, *meshes):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.fbx(
        filepath=str(path),
        use_selection=True,
        object_types={"ARMATURE", "MESH"},
        add_leaf_bones=False,
        bake_anim=animated,
        bake_anim_use_all_actions=False,
        bake_anim_use_nla_strips=False,
        bake_anim_force_startend_keying=True,
        bake_anim_simplify_factor=0.0,
        mesh_smooth_type="FACE",
    )
    log.info("Exported %s", path.relative_to(REPO) if path.is_relative_to(REPO) else path)


def stage(camera: Vec3, target: Vec3, size: int = 360, samples: int = 12) -> list[bpy.types.Object]:
    """Floor, camera, sun and sky for previews. Returns the objects so they can be removed."""
    scene = bpy.context.scene
    floor = bpy.data.objects.new("PreviewFloor", bpy.data.meshes.new("PreviewFloor"))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=40.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.data.materials.append(material("PreviewFloor", (0.55, 0.78, 0.95)))
    scene.collection.objects.link(floor)

    cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
    scene.collection.objects.link(cam)
    cam.location = camera
    cam.rotation_euler = (Vector(target) - Vector(camera)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    scene.camera = cam

    sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
    scene.collection.objects.link(sun)

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.75, 0.88, 1.0, 1)
    bg.inputs["Strength"].default_value = 0.6
    scene.world = world

    scene.view_settings.view_transform = "Standard"  # AgX/Filmic wash out the toy colours
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.image_settings.file_format = "PNG"
    return [floor, cam, sun]


def render_frames(frames: Iterable[int], out_dir: Path, prefix: str = "") -> int:
    out_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    count = 0
    for frame in frames:
        scene.frame_set(frame)
        scene.render.filepath = str(out_dir / f"{prefix}{frame:04d}.png")
        bpy.ops.render.render(write_still=True)
        count += 1
    return count
