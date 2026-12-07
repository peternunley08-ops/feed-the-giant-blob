# Blender animation pipeline

`blob_anims.py` builds the Giant Blob in Blender from `assets/Map/Templates.model.json`, using the same 14 parts, sizes and colours as the game. It rigs the blob with 8 bones, keys four animations and exports them to `assets/Animations/`. Blender is free, and the script runs without opening its window.

## Rebuild
```bash
pip install bpy                      # free Blender-as-a-module (Python 3.13)
python3 tools/blender/blob_anims.py  # add --render for preview PNGs in assets/Animations/preview/
```
With desktop Blender instead: `blender -b -P tools/blender/blob_anims.py -- --render`.

The script checks its own output before it exports: each mesh is skinned 100% to one bone (what Roblox expects), Idle loops seamlessly and every frame range is correct. If any check fails, it exits with code 1.

## Output
| File | What it is |
|---|---|
| `Blob.blend` | Editable scene with all four actions (open it in Blender to tweak keys) |
| `BlobRig.fbx` | Rig and meshes only, no animation |
| `BlobIdle.fbx` | 2.0 s loop: breathing, side sway, one blink, a pupil glance |
| `BlobGulp.fbx` | 1.0 s: mouth opens, swallow stretch, belly swells and wobbles |
| `BlobMegaPop.fbx` | 3.0 s: swells with a growing tremble and wide eyes, burst squash, springs back |
| `BlobTierUp.fbx` | 1.5 s: crouch, leap with a full spin and happy squint, squash landing |

Previews: `docs/animations/*.gif`.

## Bones
`Root → Body → {Belly, Mouth, EyeLeft → PupilLeft, EyeRight → PupilRight}`. Body's head sits on the floor, so squash and stretch stay grounded. Tongue and MouthRim ride on Mouth. The shines ride on the pupils. Blush and Sheen ride on Body.

## Into Roblox Studio (owner, by hand)
1. **Avatar → Import 3D** → `BlobRig.fbx`. Rig type: *Custom*. The body should come in about 6 studs wide. If it doesn't, set the importer's scale so it does. You get one MeshPart per part plus `AnimationController`/`Animator`.
2. **Avatar → Animation Editor** → select the imported rig → **⋯ → Import → From FBX Animation** → `BlobIdle.fbx` (repeat for each) → **Publish to Roblox** → copy the asset ID.
3. Put the IDs in `Config.luau` when a game issue wires them in.

shortcut: the game's blob is still the part-built blob animated in code by `src/client/BlobLife.luau`. These clips need a follow-up issue to swap in the skinned rig before players see them.
