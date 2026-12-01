# Third-party assets

Every model, sound, font or image that ships in this game and wasn't made by us gets one line here.
Format: name — source URL — author — license.

Free 3D packs downloaded on the owner's PC (`Documents\studio-assets\`, all CC0):
- Food Kit — https://kenney.nl/assets/food-kit — Kenney — CC0 (add a line only once a model ships)
- Ultimate Food Pack — https://quaternius.com/packs/ultimatefood.html — Quaternius — CC0
- Nature Kit — https://kenney.nl/assets/nature-kit — Kenney — CC0

## Shipped
- Audio, Roblox licensed partner library. Sound effects by Pro Sound Effects (Roblox account "ProSoundEffects", creator id 7462895450) and music by APM Music (Roblox account "APMOfficial", creator id 7462718749), from the Roblox Creator Store — https://create.roblox.com/docs/en-us/audio/assets — Pro Sound Effects / APM Music — Roblox provides these free for use inside Roblox experiences only. They may **not** be downloaded or used off-platform (trailers or videos made outside Roblox need separate rights). Every shipped ID is in `src/shared/Config.luau` (`Sounds`, `Music`, and the fireplace `Season.Ambience.SoundIds.Fireplace` 9112780193, "Fireplace Constant Burning Flame 1", Pro Sound Effects); all are listed in docs/research/2026-11-28-sound-ids.md and verified there, except the three indoor ambience IDs in `Season.Ambience.SoundIds` (Wind, ShopBell, CafeRoom), which are confirmed only by Creator Store metadata and not yet listened to (the fireplace ID was checked the same way on 2026-11-30, see docs/launch/content-audit.md).
