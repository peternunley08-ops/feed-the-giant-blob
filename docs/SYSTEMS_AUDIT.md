# Systems audit (2026-12-02)

Evidence from code reads and greps; nothing here was load tested.

## Server authority (list item 38)
- 34 `RemoteGuard.On(...)` handlers exist and no server file connects `OnServerEvent` directly
  (grep found no matches outside RemoteGuard), so every remote goes through the rate limiter.
- Not reviewed: each handler's argument validation one by one, ProfileStore budget under load,
  and whether the new Throw hold (about 2.3 throws per second) stays under the Throw rate limit
  in a crowded server. Hold-to-feed was measured at 8 throws in 3 s reaching the server; coins rose from 29,091 to 30,435 during that test, so the server accepted them (rate limit for Throw is 6 per second in Feeding.luau).

## Accessibility and settings (items 33, 34, 37)
- Settings panel already has: Music slider, Sound-effects slider (both with - / + buttons for
  gamepad), a Reduced Motion toggle (also honours the Roblox system setting), and a world-arrow toggle.
- `PopImpact.ReducedMotion()` is used in 10+ client files (AreaKit, BabiesUI, BigBangUI, HUD
  effects). New effects should call it.
- SoundFx has SFX, UI and Music groups; there is no UI-volume slider yet (the group exists).
- Missing, not built: text size option, color-blind friendly rarity cue check in the live UI,
  hold-versus-toggle option for feeding, remappable keys.

## Monetization (item 31) - needs the owner's approval before any change
- Existing live ids in `PurchaseConfig`: 3 developer products (SnackStorm, CoinPile, PartyPopper),
  3 game passes (DoubleCoins, AutoThrower, BlobPassPremium), 2 direct-purchase plot themes,
  3 coin packs. Themes are described as "never random".
- Roblox rule from the research notes: anything bought with Robux that has a random outcome must
  show real odds before the spend. Blob Babies eggs show odds in the Babies panel
  ("Common 60% / Uncommon 25% / Rare 10% / Epic 4% / Legendary 1%"); confirm they are never
  bought directly with Robux. POP mutations are documented as free only.
- No product, price or pass was created or changed here.

## Performance (item 39)
- Baseline in `docs/AUDIT.md` (60 fps Studio, 7.8k descendants). MicroProfiler and server
  script time were not measured. No automated perf regression test exists.

## Food variety (item 27)
- 6 foods (Apple, Burger, Pizza, Cake, Rainbow Donut, Galaxy Sundae), mass 1 to 120, cost 0 to 120,000.
  Each step is 2.5x to 6x the last; the visual variety is one model per food. Not changed.

## Growth stages (item 28)
- 6 Giant Blob tiers (Green, Blue, Pink, Gold, Galaxy, Rainbow). Pop mass 20 to 400,000,
  max scale 4 to 14. Stages exist as tiers; no extra visual growth stages were added.
