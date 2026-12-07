# Blender animation pipeline

These scripts build the Giant Blob and the Blob Babies in Blender from the game's own data. They rig the models, key the animations and export FBX files for Roblox Studio. Blender is free, and the scripts run without opening its window.

| Script | Builds from | Clips |
|---|---|---|
| `blob_anims.py` | `assets/Map/Templates.model.json` (BlobTemplate) | Idle, Gulp, Mega POP, Tier-Up |
| `baby_anims.py` | `src/shared/BabySpecies.luau`, `src/client/BabyLooks.luau`, `src/shared/BabyAnims.luau` | Hatch + the 12 signature moves |
| `rigkit.py` | shared helpers | none |

## Rebuild
```bash
pip install bpy                       # free Blender-as-a-module (Python 3.13)
python3 tools/blender/blob_anims.py   # add --render for preview PNGs (assets/Animations/preview/, git-ignored)
python3 tools/blender/baby_anims.py
```
With desktop Blender instead: `blender -b -P tools/blender/baby_anims.py -- --render`.

Each script checks its output before it exports, and exits with code 1 if a check fails:
- each vertex has 1–4 bone weights that add up to 1
- clips only move and rotate bones (no scale)
- frame ranges are exact
- looping clips end where they start
- the baby script also checks that its 12 ported moves match `BabyAnims.luau` and that every species uses one of them.

## Why there are no scale keys
Roblox animations can move and rotate bones, but they can't scale them. Squash and stretch is done with bones that move (`rigkit.py`):
- **Squish** (blob body, belly, baby body): a centre bone plus six bones on the surface. Each vertex is weighted to at most three of them. Moving them in or out squashes and stretches the shape.
- **Stretch** (eyes, mouth): a Low bone and a High bone, with vertices weighted by height. Moving the two together closes the eye.
- Cheeks, details and the baby's face take the weights of their centre point, so they ride along with the body surface.

## Babies: one set of clips covers all 54 species
Every species has the same body. A species only changes its colour, its details and which move it plays. So you upload 13 clips once:
- `BabyHatch`: the egg rocks harder and harder, the top pops off, the baby springs out and lands with a squash. 2.0 s.
- `BabyWobble`, `BabySquash`, `BabySpin`, `BabyRoll`, `BabyPop`, `BabyShake`, `BabyJiggle`, `BabyHop`, `BabyFloat`, `BabyTumble`, `BabyPulse`, `BabyStretch`: 1.0 s each. These are frame-for-frame ports of `BabyAnims.pose`. After the hatch, play the clip named by the species' `Anim`.

The egg is the nest egg (1.55 × 2 × 1.55, lilac), split along a zigzag crack. The baby is 2 × 1.7 × 2. Colours and details come from the Luau files on every run.

## Output (`assets/Animations/`)
| File | What it is |
|---|---|
| `Blob.blend`, `Babies.blend` | Editable scenes with every clip as an action |
| `BlobRig.fbx`, `BabyRig.fbx` | Rig and meshes only (the baby rig is plain lilac with no species details) |
| `Blob*.fbx`, `Baby*.fbx` | One clip each |

Previews: `docs/animations/`.

## Into Roblox Studio (owner, by hand)
1. **Avatar → Import 3D** → `BlobRig.fbx` or `BabyRig.fbx`. Rig type: *Custom*. Check the scale: the blob body should be 6 studs wide and the baby 2 studs. You get skinned MeshParts plus an `AnimationController`/`Animator`.
2. **Avatar → Animation Editor** → select the rig → **⋯ → Import → From FBX Animation** → a clip FBX → **Publish to Roblox** → copy the asset ID. Repeat for each clip.
3. Put the IDs in `Config.luau` when a game issue wires them in.

shortcut: the game still draws the blob and babies from plain parts and animates them in Luau (`BlobLife.luau`, `BabyHatchLook.luau`, `BabyAnims.luau`). These clips need a follow-up issue to swap in the skinned rigs before players see them. Until then the babies' details are welded parts, which don't bend with a skinned body.
