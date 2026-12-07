"""Blob Babies in Blender: egg hatch + the 12 signature moves, for all 54 species.

Run (no Blender window needed):
    python3 tools/blender/baby_anims.py                            # .blend + FBX clips
    python3 tools/blender/baby_anims.py --render [--preview-dir D]  # also preview frames

Every species shares one body (src/shared/BabySpecies.luau): what differs is its colour, its
little details (src/client/BabyLooks.luau) and which of the 12 moves in src/shared/BabyAnims.luau
it plays. So the clips are shared: one BabyHatch clip (egg rocks, cracks, baby pops out) and one
Baby<Move> clip per move. Species, colours and details are read from the Luau files on every run,
so a new species or a changed detail shows up in the renders without touching this script.
"""

from __future__ import annotations

import logging
import math
import re
import sys
from collections.abc import Callable
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import rigkit as rk  # noqa: E402
from rigkit import Joint, Pose, Squish, scl  # noqa: E402

log = logging.getLogger("baby_anims")

SPECIES_FILE = rk.REPO / "src" / "shared" / "BabySpecies.luau"
LOOKS_FILE = rk.REPO / "src" / "client" / "BabyLooks.luau"
OUT = rk.REPO / "assets" / "Animations"

# In-game sizes (studs): BabyFx/BabyHatchLook body and the BabiesUI nest egg.
BODY = (2.0, 1.7, 2.0)
EGG = (1.55, 2.0, 1.55)
EGG_COLOR = (223 / 255, 179 / 255, 1.0)
PLAIN_COLOR = (196 / 255, 169 / 255, 1.0)  # BabyFx fallback colour, used for the exported rig
HATCH_LENGTH = 61
MOVE_LENGTH = 31  # Config.BabyHatchMoveSeconds = 1


# --- species and details, read from the game's Luau ----------------------------------------

SPECIES_RE = re.compile(
    r'^\t(?:\["([^"]+)"\]|(\w+)) = (?:s|goal)\(\s*(\d+),\s*(\d+),\s*(\d+),\s*"(\w+)"', re.M
)


def load_species() -> dict[str, tuple[tuple[float, float, float], str]]:
    species = {
        (m[1] or m[2]): ((int(m[3]) / 255, int(m[4]) / 255, int(m[5]) / 255), m[6])
        for m in SPECIES_RE.finditer(SPECIES_FILE.read_text())
    }
    if len(species) != 54:
        raise RuntimeError(f"Expected 54 species in {SPECIES_FILE.name}, parsed {len(species)}")
    return species


def load_details() -> dict[str, list[tuple]]:
    """Evaluate the `details` table in BabyLooks.luau with Python ports of its helpers.

    Each detail is (shape, size, offset, color, turn) in the Luau units: size is a fraction of
    the body height, offset a fraction of the body half-size, turn a Roblox rotation matrix.
    """
    text = LOOKS_FILE.read_text()
    colors = {
        m[1]: (int(m[2]) / 255, int(m[3]) / 255, int(m[4]) / 255)
        for m in re.finditer(r"^local (\w+) = rgb\((\d+), (\d+), (\d+)\)", text, re.M)
    }
    start = text.index("local details: { [string]: { Detail } } = {")
    end = text.index("\nlocal FACE_INK")
    body = text[text.index("{", text.index("=", start)) : end].strip()

    # Luau table syntax -> Python: keys, constructors, then braces.
    py = re.sub(r'\["([^"]+)"\] =', r'"\1":', body)
    py = re.sub(r"^(\t)(\w+) =", r'\1"\2":', py, flags=re.M)
    py = py.replace("Vector3.new(", "V(").replace("CFrame.Angles(", "angles(")
    py = py.replace("math.pi", "pi").replace("{", "[").replace("}", "]")
    py = "{" + py[1:-1] + "}"

    ball, block, cylinder = "ball", "block", "cylinder"

    def V(x: float, y: float, z: float) -> Vector:
        return Vector((x, y, z))

    def rgb(r: int, g: int, b: int) -> tuple:
        return (r / 255, g / 255, b / 255)

    def piece(shape, size, offset, color, turn=None):
        return (shape, size, offset, color, turn)

    def bead(color, x, y, z, width):
        return piece(ball, Vector((width,) * 3), V(x, y, z), color)

    def cap(color, width, height, y):
        return piece(ball, V(width, height, width), V(0, y, 0), color)

    def band(color, width, height, y):
        return piece(cylinder, V(height, width, width), V(0, y, 0), color, rk.angles(0, 0, math.pi / 2))

    def flecks(color, width):
        return [
            bead(color, -0.64, 0.52, -0.52, width),
            bead(color, 0.52, 0.76, -0.37, width),
            bead(color, 0.19, 0.94, -0.32, width),
            bead(color, -0.76, -0.24, -0.53, width),
        ]

    def crown(cols, y, width):
        return [
            bead(c, math.cos(i / len(cols) * 2 * math.pi) * 0.48, y, math.sin(i / len(cols) * 2 * math.pi) * 0.48, width)
            for i, c in enumerate(cols, start=1)
        ]

    def cloud(color):
        return [cap(color, 0.49, 0.19, 1.21), bead(color, 0.08, 1.37, 0, 0.24)]

    def wings(color):
        return [
            piece(block, V(0.22, 0.43, 0.04), V(-0.68, 0.45, 0.66), color, rk.angles(0, 0, math.pi / 4)),
            piece(block, V(0.22, 0.43, 0.04), V(0.68, 0.45, 0.66), color, rk.angles(0, 0, -math.pi / 4)),
        ]

    scope = dict(colors, ball=ball, block=block, cylinder=cylinder, V=V, rgb=rgb, angles=rk.angles,
                 pi=math.pi, piece=piece, bead=bead, cap=cap, band=band, flecks=flecks,
                 crown=crown, cloud=cloud, wings=wings)
    try:
        details = eval(py, {"__builtins__": {}}, scope)  # noqa: S307 - our own repo file
    except Exception as err:
        raise RuntimeError(f"Could not read the details table in {LOOKS_FILE.name}: {err}") from err
    return {name: [d for d in (v if isinstance(v, list) else [v])] for name, v in details.items()}


# --- signature moves: Python ports of src/shared/BabyAnims.luau ---------------------------

TAU = 2 * math.pi
MovePose = tuple[float, float, float, float, float, float]  # lift, pitch, yaw, roll, wide, tall


def _s(t: float) -> float:
    return math.sin(math.pi * t)


MOVES: dict[str, Callable[[float], MovePose]] = {
    "Wobble": lambda t: (0, 0, 0, math.sin(2 * TAU * t) * 0.35 * (1 - t), 1, 1),
    "Squash": lambda t: (0, 0, 0, 0, 1 + 0.35 * _s(t), 1 - 0.4 * _s(t)),
    "Spin": lambda t: (0, 0, TAU * t, 0, 1, 1),
    "Roll": lambda t: (0, 0, 0, TAU * t, 1, 1),
    "Pop": lambda t: (1.2 * _s(t), 0, 0, 0, 1 + 0.25 * _s(t), 1 + 0.25 * _s(t)),
    "Shake": lambda t: (0, 0, math.sin(6 * TAU * t) * 0.3 * (1 - t), 0, 1, 1),
    "Jiggle": lambda t: (
        0, 0, 0, 0,
        1 + math.sin(3 * TAU * t) * 0.18 * (1 - t),
        1 - math.sin(3 * TAU * t) * 0.18 * (1 - t),
    ),
    "Hop": lambda t: (1.1 * abs(math.sin(TAU * t)), 0, 0, 0, 1, 1),
    "Float": lambda t: (0.9 * _s(t), 0, 0, 0, 1, 1),
    "Tumble": lambda t: (1.2 * _s(t), TAU * t, 0, 0, 1, 1),
    "Pulse": lambda t: (0, 0, 0, 0, 1 + 0.2 * math.sin(2 * TAU * t), 1 + 0.2 * math.sin(2 * TAU * t)),
    "Stretch": lambda t: (0, 0, 0, 0, 1 - 0.2 * _s(t), 1 + 0.5 * _s(t)),
}


def check_moves_match_luau() -> None:
    luau = set(re.findall(r"^\t(\w+) = function\(t\)", (rk.REPO / "src/shared/BabyAnims.luau").read_text(), re.M))
    if luau != set(MOVES):
        raise RuntimeError(f"BabyAnims.luau moves {sorted(luau)} != ported moves {sorted(MOVES)}")


def move_pose(move: str, frame: int) -> Pose:
    t = (frame - 1) / (MOVE_LENGTH - 1)
    if t <= 0 or t >= 1:
        lift, pitch, yaw, roll, wide, tall = 0, 0, 0, 0, 1, 1
    else:
        lift, pitch, yaw, roll, wide, tall = MOVES[move](t)
    return {
        # The egg is long gone by the time a baby plays its move: keep both shells under the floor.
        "EggTop": {"loc": (0, -5, 0)},
        "EggBottom": {"loc": (0, -5, 0)},
        "Baby": {
            "loc": (0, lift, 0),
            "rot": (math.degrees(pitch), math.degrees(yaw), math.degrees(roll)),
            "scale": (wide, tall, wide),
        }
    }


# --- rig and meshes ----------------------------------------------------------------------

BODY_CENTER = (0.0, BODY[1] / 2, 0.0)
EGG_CENTER = (0.0, EGG[1] / 2, 0.0)
CRACK_Y = 1.05  # Roblox height of the zigzag crack


def build_rig() -> tuple[rk.Rig, Squish]:
    baby = Squish("Baby", rk.rbx(BODY_CENTER), (BODY[0] / 2, BODY[1] / 2, BODY[2] / 2), "Root")
    rig = rk.Rig(
        "BabyRig",
        [
            Joint("Root", rk.rbx((0, 0, 0)), None),
            Joint("Egg", rk.rbx((0, 0, 0)), "Root"),  # rocks about the bottom of the egg
            Joint("EggTop", rk.rbx((0, 1.6, 0)), "Egg"),
            Joint("EggBottom", rk.rbx((0, 0.5, 0)), "Egg"),
            baby,
        ],
    )
    return rig, baby


def on_body(u: float, v: float, lift: float = 0.0) -> tuple[Vector, Vector]:
    """Face canvas (u right, v down, as on the SurfaceGui) -> Roblox point on the body's front
    surface (-Z) and its outward normal. The pet faces -Z, so canvas right is Roblox -X."""
    rx, ry, rz = BODY[0] / 2, BODY[1] / 2, BODY[2] / 2
    x = -(u - 0.5) * BODY[0]
    y = (0.5 - v) * BODY[1]
    inside = max(0.0, 1 - (x / rx) ** 2 - (y / ry) ** 2)
    z = -rz * math.sqrt(inside)
    normal = Vector((x / rx**2, y / ry**2, z / rz**2)).normalized()
    point = Vector((x, y + BODY_CENTER[1], z)) + normal * lift
    return point, normal


def facing(normal: Vector) -> Matrix:
    """Roblox rotation whose -Z (front) points along `normal`."""
    return (-normal).to_track_quat("Z", "Y").to_matrix()


def build_face(rig: rk.Rig) -> list[bpy.types.Object]:
    ink, shine, cheek = (30 / 255, 39 / 255, 56 / 255), (1, 1, 1), (1, 118 / 255, 158 / 255)
    parts = []

    def dot(name, u, v, w, h, color, depth=0.06, transparency=0.0):
        p, n = on_body(u, v, depth * 0.3)
        obj = rk.shape(name, "ellipsoid", (w * BODY[0], h * BODY[1], depth), tuple(p), color,
                       turn=facing(n), transparency=transparency, segments=20)
        rig.skin(obj, "Baby", rk.rbx(p))
        parts.append(obj)

    for side, label in ((-1, "Left"), (1, "Right")):
        dot("FaceEye" + label, 0.5 + side * 0.14, 0.4, 0.14, 0.17, ink)
        dot("FaceShine" + label, 0.5 + side * 0.14 + 0.02, 0.35, 0.05, 0.06, shine, depth=0.09)
        dot("FaceCheek" + label, 0.5 + side * 0.25, 0.6, 0.12, 0.1, cheek, depth=0.04, transparency=0.25)
    # Smile: lower half of an oval (canvas centre 0.5, 0.56; radii 0.09 x 0.08), as beads.
    for i in range(13):
        a = math.pi * i / 12
        p, n = on_body(0.5 + 0.09 * math.cos(a), 0.56 + 0.08 * math.sin(a), 0.02)
        obj = rk.shape(f"FaceSmile{i:02d}", "ball", (0.06, 0.06, 0.06), tuple(p), ink, segments=10)
        rig.skin(obj, "Baby", rk.rbx(p))
        parts.append(obj)
    return parts


def build_egg(rig: rk.Rig) -> list[bpy.types.Object]:
    """Egg split along a zigzag into a top shell and a bottom shell, plus a few spots."""
    import bmesh

    def zig(x: float, y: float) -> float:
        a = (math.atan2(y, x) / TAU) * 8 % 1.0
        return rk.rbx((0, CRACK_Y, 0)).z + 0.12 * (1 - 4 * abs(a - 0.5))

    shells = []
    for half in ("Top", "Bottom"):
        obj = rk.shape("Egg" + half, "ellipsoid", EGG, EGG_CENTER, EGG_COLOR, segments=64)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        doomed = [
            f for f in bm.faces
            if (f.calc_center_median().z > zig(*f.calc_center_median().xy)) != (half == "Top")
        ]
        bmesh.ops.delete(bm, geom=doomed, context="FACES")
        bm.to_mesh(obj.data)
        bm.free()
        rig.skin(obj, "Egg" + half)
        shells.append(obj)
    spot = (1.0, 0.93, 0.98)
    for i, (angle, y, w) in enumerate(((-0.5, 1.45, 0.3), (0.4, 0.65, 0.36), (2.6, 1.3, 0.28),
                                       (-2.2, 0.7, 0.32), (1.4, 1.65, 0.22))):
        r = EGG[0] / 2 * math.sqrt(max(0.0, 1 - ((y - EGG_CENTER[1]) / (EGG[1] / 2)) ** 2))
        p = Vector((math.sin(angle) * r, y, -math.cos(angle) * r))
        n = Vector((p.x / (EGG[0] / 2) ** 2, (p.y - EGG_CENTER[1]) / (EGG[1] / 2) ** 2,
                    p.z / (EGG[2] / 2) ** 2)).normalized()
        obj = rk.shape(f"EggSpot{i}", "ellipsoid", (w, w * 0.8, 0.05), tuple(p), spot,
                       turn=facing(n), segments=16)
        rig.skin(obj, "EggTop" if y > CRACK_Y + 0.1 else "EggBottom")
        shells.append(obj)
    return shells


def build_details(rig: rk.Rig, species: str, details: dict[str, list[tuple]]) -> list[bpy.types.Object]:
    half = Vector(BODY) / 2
    out = []
    for i, (kind, size, offset, color, turn) in enumerate(details.get(species, [])):
        centre = Vector(BODY_CENTER) + Vector((offset.x * half.x, offset.y * half.y, offset.z * half.z))
        obj = rk.shape(f"Detail{i}", kind, tuple(size * BODY[1]), tuple(centre), color,
                       turn=turn, segments=20)
        rig.skin(obj, "Baby", rk.rbx(centre))
        out.append(obj)
    return out


# --- hatch clip ----------------------------------------------------------------------------


def hatch_keys() -> dict[int, Pose]:
    # Baby starts squeezed small inside the egg (no bone scaling in Roblox, so the surface
    # bones pull in), the egg rocks harder and harder, the top pops off, the baby springs out.
    inside = {"Baby": {"scale": (0.3, 0.3, 0.3), "loc": (0, EGG_CENTER[1] - BODY_CENTER[1], 0)}}
    flying = {"EggTop": {"loc": (4.5, 1.0, 3.0), "rot": (0, 0, -330)}}
    # Once off-screen the top shell drops under the floor so nothing (not even a shadow) lingers.
    gone_top = {"EggTop": {"loc": (4.5, -4.0, 3.0), "rot": (0, 0, -330)}}
    gone_bottom = {"EggBottom": {"loc": (0, -2.4, 0)}}
    return {
        1: inside,
        6: rk.merge(inside, {"Egg": {"rot": (0, 0, 8)}}),
        12: {"Egg": {"rot": (0, 0, -11)}},
        18: {"Egg": {"rot": (0, 0, 14)}},
        24: {"Egg": {"rot": (0, 0, -16)}},
        28: rk.merge(inside, {"Egg": {"rot": (0, 0, 0)}, "EggTop": {"loc": (0, 0, 0)}}),
        31: {"EggTop": {"loc": (0, 0.18, 0), "rot": (0, 0, 0)}, "Egg": {"rot": (0, 0, 0)}},
        34: {
            "EggTop": {"loc": (0.6, 1.5, 0.2), "rot": (0, 0, -50)},
            "EggBottom": {"loc": (0, 0, 0)},
            "Baby": {"scale": scl(1.3, 0.75), "loc": (0, 1.0, 0)},
        },
        39: rk.merge(
            {"EggTop": {"loc": (2.2, 2.6, 1.0), "rot": (0, 0, -180)}, "EggBottom": {"loc": (0, -0.6, 0)}},
            {"Baby": {"scale": scl(1.05), "loc": (0, 1.5, 0)}},
        ),
        44: rk.merge(flying, gone_bottom, {"Baby": {"scale": scl(0.68, 1.3), "loc": (0, 0, 0)}}),
        49: rk.merge(gone_top, {"Baby": {"scale": scl(1.14), "loc": (0, 0.12, 0)}}),
        54: {"Baby": {"scale": scl(0.95), "loc": (0, 0, 0)}},
        58: {"Baby": {"scale": (1, 1, 1)}},
        HATCH_LENGTH: rk.merge(gone_top, gone_bottom),
    }


# --- main ----------------------------------------------------------------------------------


def representative(species: dict, move: str) -> str:
    return next(name for name, (_, anim) in species.items() if anim == move)


def main(argv: list[str]) -> None:
    logging.basicConfig(level=logging.INFO, format="%(name)s: %(message)s")
    render = "--render" in argv
    preview = Path(argv[argv.index("--preview-dir") + 1]) if "--preview-dir" in argv else OUT / "preview"

    species = load_species()
    details = load_details()
    check_moves_match_luau()
    unknown = {n for n, (_, a) in species.items() if a not in MOVES} | (set(details) - set(species))
    if unknown:
        raise RuntimeError(f"Species with unknown moves or details for unknown species: {sorted(unknown)}")
    log.info("Read %d species (%d with details) and %d moves", len(species), len(details), len(MOVES))

    rk.reset_scene()
    rig, _ = build_rig()
    arm = rig.build_armature()
    body = rk.shape("Body", "ellipsoid", BODY, BODY_CENTER, PLAIN_COLOR, segments=40)
    rig.skin(body, "Baby")
    meshes = [body, *build_face(rig), *build_egg(rig)]

    clips = {"BabyHatch": HATCH_LENGTH}
    rig.bake_keys("BabyHatch", HATCH_LENGTH, hatch_keys())
    for move in MOVES:
        rig.bake(f"Baby{move}", MOVE_LENGTH, lambda f, m=move: move_pose(m, f))
        clips[f"Baby{move}"] = MOVE_LENGTH
    rk.self_check(rig, meshes, clips, loops=[n for n in clips if n != "BabyHatch"])

    OUT.mkdir(parents=True, exist_ok=True)
    rk.rest_pose(arm)
    rk.export_fbx(arm, meshes, OUT / "BabyRig.fbx", animated=False)
    for name in clips:
        rk.set_action(arm, name)
        rk.export_fbx(arm, meshes, OUT / f"{name}.fbx", animated=True)

    if render:
        props = rk.stage(camera=(2.9, 7.2, 2.6), target=(0, 0, 1.0), size=240, samples=8)
        body_mat = body.data.materials[0].node_tree.nodes["Principled BSDF"]
        shown: list[bpy.types.Object] = []

        def dress(name: str) -> None:
            for obj in shown:
                bpy.data.objects.remove(obj)
            shown[:] = build_details(rig, name, details)
            body_mat.inputs["Base Color"].default_value = (*species[name][0], 1)

        # One still of every species, the hatch once, and each move on a species that uses it.
        rk.set_action(arm, "BabyHatch")
        for i, name in enumerate(species):
            dress(name)
            rk.render_frames([HATCH_LENGTH], preview / "species", prefix=f"{i:02d}_")
        dress("Sprout")
        rk.render_frames(range(1, HATCH_LENGTH + 1), preview / "BabyHatch")
        for move in MOVES:
            dress(representative(species, move))
            rk.set_action(arm, f"Baby{move}")
            rk.render_frames(range(1, MOVE_LENGTH + 1), preview / f"Baby{move}")
            log.info("Rendered Baby%s", move)
        for obj in (*props, *shown):
            bpy.data.objects.remove(obj)
        body_mat.inputs["Base Color"].default_value = (*PLAIN_COLOR, 1)
        (preview / "species_order.txt").write_text("\n".join(species))

    rk.set_action(arm, "BabyHatch")
    blend = OUT / "Babies.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)
    log.info("Saved %s", blend.relative_to(rk.REPO))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    try:
        main(args)
    except Exception:
        log.exception("Baby animation build failed")
        sys.exit(1)
