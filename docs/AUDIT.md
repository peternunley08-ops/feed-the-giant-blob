# Audit (Phase 0), 2026-12-02

Evidence-based snapshot. Nothing here is invented; items marked "not measured" were not.

## Architecture
- Rojo project (`default.project.json`): `src/server` to ServerScriptService, `src/client` to StarterPlayerScripts, `src/shared` to ReplicatedStorage, `assets/Map/*.model.json` to Workspace.Map. Most of the world (home areas, village, decor, HUD) is built by scripts at runtime, so Studio's Edit view looks bare; use Play.
- Tunables live in `src/shared/Config.luau` (about 2.8k lines). Specs are `*.spec.luau` modules run from Studio (no CLI runner; see the Studio command in each spec header).
- ProfileStore is the saving library (`src/server/Packages`). Remotes go through `RemoteGuard` (rate limits).

## Creature systems today (not yet one Blob ecosystem)
| System | Where | Saved fields |
|---|---|---|
| Giant Blob tier ladder | `server/Blobs.luau`, `shared/BlobMath.luau` | Tier, Mass, Mutation, TiersUnlocked, Pops, BigBangs |
| Starter blob look | `server/StarterBlob.luau` | StarterBlob |
| Blob-dex (mutation grid) | `client/BlobDex.luau` | DexCells, DexClaimedRows/Cols |
| Blob Babies (egg, hatch, equip) | `server/Babies.luau`, `client/BabiesUI.luau`, `client/LeashPets.luau` | Eggs, Babies, EquippedBabies, GoldenEggs |
| Nibblet (timed pest) | `server/Nibblet.luau` | none |
| Shapes, Wardrobe | Config.BigBangShapes / Config.Wardrobe | Shapes, Shape, Cosmetics, Equipped |
- Saved data has NO schema version. Migration today is ProfileStore Reconcile plus per-module normalizers. Any rename of Eggs/Babies/EquippedBabies needs a hand-written migration, and the legacy-to-Blob mapping needs the owner's approval first.

## Map
- Diagram: `docs/MAP_CURRENT.svg` (drawn from Config.HomeAreas and the home-areas design doc; a diagram, not a screenshot).
- 18 home areas (Config.HomeAreas.List) plus plot lanes, Squish Park, Blobmas Village, Frozen Lake, Winter Market, Sky Islands, Hillside Lodge, Candy Cliffs, Bubble Lagoon. The owner finds this too busy and wants about 5 meaningful areas.
- Four home areas are flagged `Shard = true` (Fountain, Grove, Squishworks, Commons) as the hub for the Gloopstar story; the other 14 are unchanged.

## Performance baseline (Studio Play, capture viewport 895x350, one run)
- Workspace descendants 7798, parts 6389, particle emitters 75, lights 77, surface/billboard GUIs 80, beams 6.
- Heartbeat 16.7 ms average (60 fps), worst 19.2 ms over 241 frames. Total memory about 3.2 GB (Studio, not a player client).
- Not measured: MicroProfiler, remote traffic, server script time, DataStore budget, crowded servers, 1440p/4K.

## Test status (Studio Edit mode, 72 spec modules)
- 68 pass, 4 fail: `HomeRaceMath.spec` ("edges count", float edge, likely old), `PopupQueue.spec` (needs a touch device), `AuditSaves.spec` and `StarterBlob.spec` (module load error; cause not investigated, they passed earlier in the day).
- No automated test covers hold-to-feed input, HUD layout at 1440p/4K, or the new shards visually.

## Known issues
- Console: `rbxassetid://203785492` fails ("Asset type does not match requested type"), 6 times per Play start.
- Console: MapBoards logs 6 "skipped ... something already stands there" lines.
- Hold-to-feed, PC HUD scale and POP tick were built and linted but not hand-tested.
- Breathing outline distortion not reproduced yet; the client BlobLife glow Highlight adorns all 14 blob parts, the server TierHighlight is disabled.

## Not started
Unified Blob registry (60 species), rarity framework, Blobdex redesign, customization, objectives rework, economy simulation, monetization review. Monetization and the legacy migration need owner approval before any live product or destructive save change.
