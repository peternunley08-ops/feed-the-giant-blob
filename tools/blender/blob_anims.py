"""Build the Giant Blob in Blender, rig it, key its animations and export them.

Run (no Blender window needed):
    python3 tools/blender/blob_anims.py                           # .blend + one FBX per clip
    python3 tools/blender/blob_anims.py --render [--preview-dir D] # also renders preview frames

The mesh comes straight from assets/Map/Templates.model.json (BlobTemplate), so the Blender blob
has the same 14 parts, sizes and colours as the in-game one. See rigkit.py for how squash and
stretch are done with moving bones only (Roblox animations cannot scale bones).
"""

from __future__ import annotations

import json
import logging
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy  # noqa: E402

import rigkit as rk  # noqa: E402
from rigkit import Joint, Pose, Squish, Stretch, merge, scl  # noqa: E402

log = logging.getLogger("blob_anims")

TEMPLATE = rk.REPO / "assets" / "Map" / "Templates.model.json"
OUT = rk.REPO / "assets" / "Animations"

# Template part -> (element it is skinned to, follow its centre instead of being shaped by it).
PART_SKIN: dict[str, tuple[str, bool]] = {
    "Body": ("Body", False),
    "Belly": ("Belly", False),
    "Mouth": ("Mouth", False),
    "MouthRim": ("Mouth", False),
    "Tongue": ("Mouth", False),
    "EyeLeft": ("EyeLeft", False),
    "EyeRight": ("EyeRight", False),
    "PupilLeft": ("PupilLeft", False),
    "PupilRight": ("PupilRight", False),
    "ShineLeft": ("PupilLeft", False),
    "ShineRight": ("PupilRight", False),
    "BlushLeft": ("Body", True),
    "BlushRight": ("Body", True),
    "Sheen": ("Body", True),
}


def load_template() -> tuple[list[dict], float]:
    data = json.loads(TEMPLATE.read_text())
    template = next((c for c in data["Children"] if c["Name"] == "BlobTemplate"), None)
    if template is None:
        raise RuntimeError(f"BlobTemplate not found in {TEMPLATE}")
    ground = template["Properties"]["WorldPivotData"]["OptionalCFrame"]["position"][1]
    parts = [c for c in template["Children"] if c["ClassName"] == "Part"]
    for part in parts:
        if part["Properties"]["CFrame"][3:] != [1, 0, 0, 0, 1, 0, 0, 0, 1]:
            raise RuntimeError(f"{part['Name']} is rotated; this builder only handles upright parts")
    missing = {p["Name"] for p in parts} ^ set(PART_SKIN)
    if missing:
        raise RuntimeError(f"BlobTemplate parts and PART_SKIN differ: {sorted(missing)}")
    log.info("Loaded %d parts from BlobTemplate (ground y=%.2f)", len(parts), ground)
    return parts, ground


def build_rig(parts: list[dict], ground: float) -> rk.Rig:
    props = {p["Name"]: p["Properties"] for p in parts}

    def at(name: str):
        return rk.rbx(props[name]["CFrame"][:3], ground)

    bx, by, bz = props["Body"]["Size"]
    body = Squish("Body", at("Body"), (bx / 2, by / 2, bz / 2), "Root", grounded=True)
    lx, ly, lz = props["Belly"]["Size"]
    elements: list = [
        Joint("Root", rk.rbx((0, ground, 0), ground), None),
        body,
        Squish("Belly", at("Belly"), (lx / 2, ly / 2, lz / 2), "Body", follow=body),
        Stretch("Mouth", at("Mouth"), props["Mouth"]["Size"][1] / 2, "Body", follow=body),
    ]
    for side in ("Left", "Right"):
        half = props["Eye" + side]["Size"][1] / 2
        elements.append(Stretch("Eye" + side, at("Eye" + side), half, "Body", follow=body))
        # Pupils share the eye's height band so they close with it, but can glance on their own.
        elements.append(Stretch("Pupil" + side, at("Eye" + side), half, "Eye" + side))
    return rk.Rig("BlobRig", elements)


def build_meshes(rig: rk.Rig, parts: list[dict], ground: float) -> list[bpy.types.Object]:
    meshes = []
    for part in parts:
        props = part["Properties"]
        obj = rk.shape(
            part["Name"],
            "ball" if props.get("Shape") == "Ball" else "ellipsoid",
            tuple(props["Size"]),
            tuple(props["CFrame"][:3]),
            tuple(props["Color"]),
            ground=ground,
            neon=props.get("Material") == "Neon",
            transparency=float(props.get("Transparency", 0)),
            segments=40,
        )
        element, follows = PART_SKIN[part["Name"]]
        rig.skin(obj, element, rk.rbx(props["CFrame"][:3], ground) if follows else None)
        meshes.append(obj)
    return meshes


# --- clips ---------------------------------------------------------------------------------


def eyes(up: float) -> Pose:
    """Both eyes (and their pupils) at height scale `up`: 0.1 = closed, 1.25 = wide."""
    pose: Pose = {}
    for side in ("Left", "Right"):
        pose["Eye" + side] = {"scale": (1, up, 1)}
        pose["Pupil" + side] = {"scale": (1, up, 1)}
    return pose


def glance(x: float) -> Pose:
    return {"PupilLeft": {"loc": (x, 0, 0)}, "PupilRight": {"loc": (x, 0, 0)}}


def idle_keys() -> dict[int, Pose]:
    # 2s breathing loop with a side lean, one blink and a pupil glance.
    keys: dict[int, Pose] = {}
    for frame, breath, lean in ((16, 1, 3), (31, 0, 0), (46, -1, -3)):
        keys[frame] = {"Body": {"scale": scl(1 + 0.04 * breath), "rot": (0, 0, lean)}}
    keys[38] = eyes(1)
    keys[41] = eyes(0.1)
    keys[44] = eyes(1)
    for frame, x in ((10, 0.0), (20, 0.12), (50, -0.12), (56, 0.0)):
        keys[frame] = merge(keys.get(frame, {}), glance(x))
    return keys


def gulp_keys() -> dict[int, Pose]:
    # Anticipate, mouth opens, swallow-stretch with a squint, belly swells and wobbles back.
    # Belly depth stays at 1 so the swelling belly never pushes out over the mouth.
    return {
        5: {"Body": {"scale": scl(0.9)}, "Mouth": {"scale": (1, 1.6, 1)}},
        8: {"Mouth": {"scale": (1, 1.8, 1)}},
        11: merge({"Body": {"scale": scl(1.12)}, "Mouth": {"scale": (1, 0.35, 1)}}, eyes(0.45)),
        15: merge(
            {"Body": {"scale": scl(0.95, 1.06)}, "Belly": {"scale": (1.22, 1.18, 1.0)}}, eyes(1)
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
    keys[21] = merge(keys[21], eyes(1.1))
    keys[59] = merge(keys[59], eyes(1.25))
    keys[64] = merge({"Body": {"scale": scl(0.55, 1.55), "loc": (0, 0, 0)}}, eyes(0.3))
    keys[69] = merge({"Body": {"scale": scl(1.3)}}, eyes(1.2))
    keys[75] = merge({"Body": {"scale": scl(0.9)}}, eyes(1))
    keys[81] = {"Body": {"scale": scl(1.04)}}
    keys[86] = {"Body": {"scale": scl(0.99)}}
    return keys


def tier_up_keys() -> dict[int, Pose]:
    # Crouch, leap with a full spin, happy squint at the top, squash landing.
    return {
        7: {"Body": {"scale": scl(0.78)}, "Root": {"loc": (0, 0, 0), "rot": (0, 0, 0)}},
        13: {"Body": {"scale": scl(1.18)}, "Root": {"loc": (0, 3.0, 0)}},
        19: merge(
            {"Body": {"scale": scl(1.0)}, "Root": {"loc": (0, 4.2, 0), "rot": (0, 180, 0)}},
            eyes(0.35),
        ),
        25: merge(
            {"Body": {"scale": scl(1.1)}, "Root": {"loc": (0, 0.6, 0), "rot": (0, 340, 0)}},
            eyes(0.35),
        ),
        27: merge(
            {"Body": {"scale": scl(0.72)}, "Root": {"loc": (0, 0, 0), "rot": (0, 360, 0)}},
            eyes(1),
        ),
        33: {"Body": {"scale": scl(1.07)}},
        38: {"Body": {"scale": scl(0.97)}},
        # Hold the spin at 360 (same look as 0) so the rest key does not unwind it.
        44: {"Root": {"rot": (0, 360, 0)}},
        45: {"Root": {"rot": (0, 0, 0)}},
    }


CLIPS: dict[str, tuple[int, dict[int, Pose]]] = {
    "BlobIdle": (61, idle_keys()),
    "BlobGulp": (31, gulp_keys()),
    "BlobMegaPop": (91, mega_pop_keys()),
    "BlobTierUp": (45, tier_up_keys()),
}


def main(argv: list[str]) -> None:
    logging.basicConfig(level=logging.INFO, format="%(name)s: %(message)s")
    render = "--render" in argv
    preview = Path(argv[argv.index("--preview-dir") + 1]) if "--preview-dir" in argv else OUT / "preview"

    rk.reset_scene()
    parts, ground = load_template()
    rig = build_rig(parts, ground)
    arm = rig.build_armature()
    meshes = build_meshes(rig, parts, ground)
    for name, (length, keys) in CLIPS.items():
        rig.bake_keys(name, length, keys)
    rk.self_check(rig, meshes, {n: c[0] for n, c in CLIPS.items()}, loops=["BlobIdle"])

    OUT.mkdir(parents=True, exist_ok=True)
    rk.rest_pose(arm)
    rk.export_fbx(arm, meshes, OUT / "BlobRig.fbx", animated=False)
    for name in CLIPS:
        rk.set_action(arm, name)
        rk.export_fbx(arm, meshes, OUT / f"{name}.fbx", animated=True)

    if render:
        props = rk.stage(camera=(9.0, -19.0, 9.5), target=(0, 0, 4.0))
        for name in CLIPS:
            length = rk.set_action(arm, name)
            rk.render_frames(range(1, length + 1), preview / name)
            log.info("Rendered %s", name)
        for obj in props:
            bpy.data.objects.remove(obj)

    rk.set_action(arm, "BlobIdle")
    blend = OUT / "Blob.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)
    log.info("Saved %s", blend.relative_to(rk.REPO))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    try:
        main(args)
    except Exception:
        log.exception("Blob animation build failed")
        sys.exit(1)
