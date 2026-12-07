"""Build the Giant Blob in Blender, rig it, key its animations and export them.

Run (no Blender window needed):
    python3 tools/blender/blob_anims.py            # .blend + one FBX per animation
    python3 tools/blender/blob_anims.py --render   # also renders preview frames

Needs the free `bpy` module (`pip install bpy`) or Blender itself:
    blender -b -P tools/blender/blob_anims.py -- --render

The mesh comes straight from assets/Map/Templates.model.json (BlobTemplate), so the
Blender blob has the same 14 parts, sizes and colours as the in-game one. Each part is a
separate mesh skinned 100% to one bone, which Roblox's 3D Importer turns into one
MeshPart per part under a single rig.

Coordinates: Roblox (x, y, z) -> Blender (x, -z, y - pivotY). The blob faces Blender -Y
(Front view) and its base sits on the origin, so a scaled Body bone squashes into the floor.
"""

from __future__ import annotations

import json
import logging
import math
import sys
from dataclasses import dataclass
from pathlib import Path

import bpy
from mathutils import Vector

log = logging.getLogger("blob_anims")

REPO = Path(__file__).resolve().parents[2]
TEMPLATE = REPO / "assets" / "Map" / "Templates.model.json"
OUT = REPO / "assets" / "Animations"
FPS = 30

# Bone -> (parent, Roblox head position). Every bone points straight up (+Z),
# so a pose bone's local Y is "up" and local X is the blob's sideways axis.
BONES: dict[str, tuple[str | None, tuple[float, float, float]]] = {
    "Root": (None, (0.0, 1.2, 0.0)),
    "Body": ("Root", (0.0, 1.2, 0.0)),
    "Belly": ("Body", (0.0, 3.45, 1.85)),
    "Mouth": ("Body", (0.0, 3.42, 2.7)),
    "EyeLeft": ("Body", (-1.1, 5.05, 2.4)),
    "EyeRight": ("Body", (1.1, 5.05, 2.4)),
    "PupilLeft": ("EyeLeft", (-1.1, 5.05, 2.5)),
    "PupilRight": ("EyeRight", (1.1, 5.05, 2.5)),
}
# Part -> bone it rides on. Parts not listed ride on Body.
PART_BONE = {
    "Belly": "Belly",
    "Mouth": "Mouth",
    "MouthRim": "Mouth",
    "Tongue": "Mouth",
    "EyeLeft": "EyeLeft",
    "EyeRight": "EyeRight",
    "PupilLeft": "PupilLeft",
    "PupilRight": "PupilRight",
    "ShineLeft": "PupilLeft",
    "ShineRight": "PupilRight",
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    size: tuple[float, float, float]
    color: tuple[float, float, float]
    position: tuple[float, float, float]
    ball: bool
    neon: bool
    transparency: float


def to_blender(p: tuple[float, float, float], pivot_y: float) -> Vector:
    x, y, z = p
    return Vector((x, -z, y - pivot_y))


def load_template() -> tuple[list[PartSpec], float]:
    data = json.loads(TEMPLATE.read_text())
    template = next((c for c in data["Children"] if c["Name"] == "BlobTemplate"), None)
    if template is None:
        raise RuntimeError(f"BlobTemplate not found in {TEMPLATE}")
    pivot_y = template["Properties"]["WorldPivotData"]["OptionalCFrame"]["position"][1]
    parts: list[PartSpec] = []
    for child in template["Children"]:
        if child["ClassName"] != "Part":
            continue
        props = child["Properties"]
        if props["CFrame"][3:] != [1, 0, 0, 0, 1, 0, 0, 0, 1]:
            raise RuntimeError(f"{child['Name']} is rotated; this builder only handles upright parts")
        parts.append(
            PartSpec(
                name=child["Name"],
                size=tuple(props["Size"]),
                color=tuple(props["Color"]),
                position=tuple(props["CFrame"][:3]),
                ball=props.get("Shape") == "Ball",
                neon=props.get("Material") == "Neon",
                transparency=float(props.get("Transparency", 0)),
            )
        )
    log.info("Loaded %d parts from BlobTemplate (pivot y=%.2f)", len(parts), pivot_y)
    return parts, pivot_y


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.unit_settings.system = "METRIC"


def make_material(spec: PartSpec) -> bpy.types.Material:
    mat = bpy.data.materials.new(spec.name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    rgba = (*spec.color, 1.0)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.35
    if spec.neon:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = 2.0
    if spec.transparency > 0:
        bsdf.inputs["Alpha"].default_value = 1.0 - spec.transparency
    mat.diffuse_color = rgba
    return mat


def build_armature(pivot_y: float) -> bpy.types.Object:
    arm_data = bpy.data.armatures.new("BlobRig")
    arm = bpy.data.objects.new("BlobRig", arm_data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head) in BONES.items():
        bone = arm_data.edit_bones.new(name)
        bone.head = to_blender(head, pivot_y)
        length = 6.0 if name in ("Root", "Body") else 0.6
        bone.tail = bone.head + Vector((0.0, 0.0, length))
        bone.roll = 0.0
        if parent:
            bone.parent = arm_data.edit_bones[parent]
            bone.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    return arm


def build_part(spec: PartSpec, pivot_y: float, arm: bpy.types.Object) -> bpy.types.Object:
    # Roblox Ball = sphere of the smallest side; Sphere SpecialMesh = ellipsoid filling the box.
    sx, sy, sz = spec.size
    radii = (min(spec.size) / 2,) * 3 if spec.ball else (sx / 2, sz / 2, sy / 2)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=1.0)
    obj = bpy.context.active_object
    obj.name = spec.name
    obj.data.name = spec.name
    obj.location = to_blender(spec.position, pivot_y)
    obj.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.object.shade_smooth()
    obj.data.materials.append(make_material(spec))

    bone = PART_BONE.get(spec.name, "Body")
    group = obj.vertex_groups.new(name=bone)
    group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    return obj


# --- animation -----------------------------------------------------------------------

Pose = dict[str, dict[str, tuple[float, float, float]]]


def scl(up: float, side: float | None = None) -> tuple[float, float, float]:
    """Volume-ish squash: stretching up thins the sides unless `side` is given."""
    s = side if side is not None else 1.0 / math.sqrt(up)
    return (s, up, s)


def key_action(
    arm: bpy.types.Object, name: str, length: int, keys: dict[int, Pose]
) -> bpy.types.Action:
    """Create `name` with every bone keyed at rest on frame 1 and `length`, plus `keys`."""
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action

    def apply(frame: int, pose: Pose) -> None:
        for bone, channels in pose.items():
            pb = arm.pose.bones[bone]
            for channel, value in channels.items():
                if channel == "rot":
                    pb.rotation_euler = [math.radians(v) for v in value]
                    pb.keyframe_insert("rotation_euler", frame=frame)
                elif channel == "loc":
                    pb.location = value
                    pb.keyframe_insert("location", frame=frame)
                elif channel == "scale":
                    pb.scale = value
                    pb.keyframe_insert("scale", frame=frame)
                else:
                    raise ValueError(f"{name}: unknown channel {channel!r}")

    rest: Pose = {
        b: {"loc": (0, 0, 0), "rot": (0, 0, 0), "scale": (1, 1, 1)} for b in BONES
    }
    apply(1, rest)
    apply(length, rest)
    for frame in sorted(keys):
        if not 1 <= frame <= length:
            raise ValueError(f"{name}: key {frame} outside 1..{length}")
        apply(frame, keys[frame])
    action.frame_range = (1, length)
    log.info("Keyed %s (%d frames, %.2fs)", name, length, (length - 1) / FPS)
    return action


def both_eyes(scale: tuple[float, float, float]) -> Pose:
    return {"EyeLeft": {"scale": scale}, "EyeRight": {"scale": scale}}


def merge(*poses: Pose) -> Pose:
    out: Pose = {}
    for pose in poses:
        for bone, channels in pose.items():
            out.setdefault(bone, {}).update(channels)
    return out


def idle_keys() -> dict[int, Pose]:
    # 2s breathing loop with a sideways sway, one blink and a pupil glance.
    keys: dict[int, Pose] = {}
    for frame, breath, sway in ((16, 1, 3), (31, 0, 0), (46, -1, -3)):
        keys[frame] = {"Body": {"scale": scl(1 + 0.04 * breath), "rot": (0, 0, sway)}}
    keys[38] = both_eyes((1, 1, 1))
    keys[41] = both_eyes((1.05, 0.1, 1))
    keys[44] = both_eyes((1, 1, 1))
    for frame, x in ((10, 0.0), (20, 0.12), (50, -0.12), (56, 0.0)):
        keys[frame] = merge(
            keys.get(frame, {}),
            {"PupilLeft": {"loc": (x, 0, 0)}, "PupilRight": {"loc": (x, 0, 0)}},
        )
    return keys


def gulp_keys() -> dict[int, Pose]:
    # Anticipate, mouth opens, swallow-stretch, belly swells and wobbles back.
    # Belly bone axes: x = width, y = height, z = depth. Depth stays at 1 so the
    # swelling belly never pushes out over the mouth.
    return {
        5: {"Body": {"scale": scl(0.9)}, "Mouth": {"scale": (1.1, 1.6, 1.1)}},
        8: {"Mouth": {"scale": (1.15, 1.8, 1.1)}},
        11: merge(
            {"Body": {"scale": scl(1.12)}, "Mouth": {"scale": (0.9, 0.35, 1)}},
            both_eyes((1.05, 0.45, 1)),
        ),
        15: merge(
            {"Body": {"scale": scl(0.95, 1.06)}, "Belly": {"scale": (1.22, 1.18, 1.0)}},
            both_eyes((1, 1, 1)),
        ),
        19: {"Belly": {"scale": (0.94, 0.95, 1.0)}, "Body": {"scale": scl(1.02)}},
        23: {"Belly": {"scale": (1.07, 1.05, 1.0)}, "Mouth": {"scale": (1, 1, 1)}},
        27: {"Belly": {"scale": (0.98, 0.99, 1.0)}, "Body": {"scale": (1, 1, 1)}},
    }


def mega_pop_keys() -> dict[int, Pose]:
    # 2s swell with a growing tremble and wide eyes, then a burst squash and spring back.
    keys: dict[int, Pose] = {}
    for frame in range(3, 61, 2):
        t = (frame - 1) / 60
        swell = 1 + 0.35 * t * t
        shake = 0.04 + 0.22 * t
        side = shake if (frame // 2) % 2 else -shake
        keys[frame] = {"Body": {"scale": (swell, swell, swell), "loc": (side, 0, 0)}}
    keys[60] = merge(keys.get(60, {}), both_eyes((1.25, 1.25, 1.25)))
    keys[20] = merge(keys.get(20, {}), both_eyes((1.1, 1.1, 1.1)))
    keys[64] = merge(
        {"Body": {"scale": scl(0.55, 1.55), "loc": (0, 0, 0)}}, both_eyes((1.3, 0.3, 1))
    )
    keys[69] = merge({"Body": {"scale": scl(1.3)}}, both_eyes((1, 1.2, 1)))
    keys[75] = merge({"Body": {"scale": scl(0.9)}}, both_eyes((1, 1, 1)))
    keys[81] = {"Body": {"scale": scl(1.04)}}
    keys[86] = {"Body": {"scale": scl(0.99)}}
    return keys


def tier_up_keys() -> dict[int, Pose]:
    # Crouch, leap with a full spin, happy squint at the top, squash landing.
    happy = both_eyes((1.05, 0.35, 1))
    return {
        7: {"Body": {"scale": scl(0.78)}, "Root": {"loc": (0, 0, 0), "rot": (0, 0, 0)}},
        13: {"Body": {"scale": scl(1.18)}, "Root": {"loc": (0, 3.0, 0)}},
        19: merge(
            {"Body": {"scale": scl(1.0)}, "Root": {"loc": (0, 4.2, 0), "rot": (0, 180, 0)}},
            happy,
        ),
        25: merge(
            {"Body": {"scale": scl(1.1)}, "Root": {"loc": (0, 0.6, 0), "rot": (0, 340, 0)}},
            happy,
        ),
        27: merge(
            {"Body": {"scale": scl(0.72)}, "Root": {"loc": (0, 0, 0), "rot": (0, 360, 0)}},
            both_eyes((1, 1, 1)),
        ),
        33: {"Body": {"scale": scl(1.07)}},
        38: {"Body": {"scale": scl(0.97)}},
        # Keep the spin at 360 to the end so the rest key does not unwind it.
        44: {"Root": {"rot": (0, 360, 0)}},
        45: {"Root": {"rot": (0, 0, 0)}},
    }


ANIMATIONS: dict[str, tuple[int, dict[int, Pose]]] = {
    "BlobIdle": (61, idle_keys()),
    "BlobGulp": (31, gulp_keys()),
    "BlobMegaPop": (91, mega_pop_keys()),
    "BlobTierUp": (45, tier_up_keys()),
}


# --- checks, export, render ----------------------------------------------------------


def self_check(arm: bpy.types.Object, meshes: list[bpy.types.Object]) -> None:
    """Roblox skinning rules plus a seamless Idle loop. Raises on the first failure."""
    bone_names = {b.name for b in arm.data.bones}
    for obj in meshes:
        groups = [g.name for g in obj.vertex_groups]
        if len(groups) != 1 or groups[0] not in bone_names:
            raise AssertionError(f"{obj.name}: expected one bone vertex group, got {groups}")
        for v in obj.data.vertices:
            if len(v.groups) != 1 or abs(v.groups[0].weight - 1.0) > 1e-6:
                raise AssertionError(f"{obj.name}: vertex {v.index} is not 100% on one bone")
    idle = bpy.data.actions["BlobIdle"]
    for fcurve in _fcurves(idle):
        start, end = fcurve.evaluate(1), fcurve.evaluate(61)
        if abs(start - end) > 1e-5:
            raise AssertionError(f"BlobIdle does not loop on {fcurve.data_path}: {start} vs {end}")
    for name, (length, _) in ANIMATIONS.items():
        rng = bpy.data.actions[name].frame_range
        if (round(rng[0]), round(rng[1])) != (1, length):
            raise AssertionError(f"{name}: frame range {tuple(rng)} != (1, {length})")
    log.info("Self-check passed: %d meshes, %d bones, %d animations", len(meshes), len(bone_names), len(ANIMATIONS))


def _fcurves(action: bpy.types.Action):
    # Blender 4.4+ keeps curves in layered channelbags; older versions on action.fcurves.
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves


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
    log.info("Exported %s", path.relative_to(REPO))


def set_action(arm: bpy.types.Object, name: str) -> int:
    length = ANIMATIONS[name][0]
    action = bpy.data.actions[name]
    arm.animation_data.action = action
    if hasattr(arm.animation_data, "action_suitable_slots") and action.slots:
        arm.animation_data.action_slot = action.slots[0]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, length
    scene.frame_set(1)
    return length


def setup_render_stage() -> None:
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    floor = bpy.context.active_object
    floor.name = "PreviewFloor"
    mat = bpy.data.materials.new("PreviewFloor")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.78, 0.95, 1)
    floor.data.materials.append(mat)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (9.0, -19.0, 9.5)
    direction = Vector((0, 0, 4.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam_data.lens = 50
    scene.camera = cam

    sun_data = bpy.data.lights.new("PreviewSun", "SUN")
    sun_data.energy = 3.0
    sun = bpy.data.objects.new("PreviewSun", sun_data)
    sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
    scene.collection.objects.link(sun)

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.88, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world

    scene.view_settings.view_transform = "Standard"  # AgX/Filmic wash out the toy colours
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 360
    scene.render.image_settings.file_format = "PNG"


def render_previews(arm: bpy.types.Object, out_dir: Path) -> None:
    setup_render_stage()
    scene = bpy.context.scene
    for name in ANIMATIONS:
        length = set_action(arm, name)
        frames_dir = out_dir / name
        frames_dir.mkdir(parents=True, exist_ok=True)
        for frame in range(1, length + 1):
            scene.frame_set(frame)
            scene.render.filepath = str(frames_dir / f"{frame:04d}.png")
            bpy.ops.render.render(write_still=True)
        log.info("Rendered %d frames of %s to %s", length, name, frames_dir)
    for obj in ("PreviewFloor", "PreviewCam", "PreviewSun"):
        bpy.data.objects.remove(bpy.data.objects[obj])


def main(argv: list[str]) -> None:
    logging.basicConfig(level=logging.INFO, format="%(name)s: %(message)s")
    render = "--render" in argv
    preview_dir = Path(argv[argv.index("--preview-dir") + 1]) if "--preview-dir" in argv else OUT / "preview"

    reset_scene()
    parts, pivot_y = load_template()
    arm = build_armature(pivot_y)
    meshes = [build_part(spec, pivot_y, arm) for spec in parts]
    for name, (length, keys) in ANIMATIONS.items():
        key_action(arm, name, length, keys)
    self_check(arm, meshes)

    OUT.mkdir(parents=True, exist_ok=True)
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location, pb.rotation_euler, pb.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)
    export_fbx(arm, meshes, OUT / "BlobRig.fbx", animated=False)
    for name in ANIMATIONS:
        set_action(arm, name)
        export_fbx(arm, meshes, OUT / f"{name}.fbx", animated=True)

    if render:
        render_previews(arm, preview_dir)

    set_action(arm, "BlobIdle")
    blend = OUT / "Blob.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)
    log.info("Saved %s", blend.relative_to(REPO))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    try:
        main(args)
    except Exception:
        log.exception("Blob animation build failed")
        sys.exit(1)
