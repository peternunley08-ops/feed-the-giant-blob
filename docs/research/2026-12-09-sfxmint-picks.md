# SFXMint sound picks for Feed the Giant Blob

Researched 2026-12-09. Read-only browsing: no account, no downloads, no purchases.

## What SFXMint is

- **Site:** https://sfxmint.com — a library of 10,000+ sound effects.
- **License:** library sounds are **CC0 1.0** (public domain, no attribution, commercial use OK). Sounds made in its paid "AI Studio" are **not** CC0, so only use library sounds.
- **Free limit:** 3 downloads a day (MP3). Paid packs start at $5.99. Do not buy anything without the owner's OK.
- **Roblox:** SFXMint has no Roblox asset IDs. Every file has to be uploaded to Roblox by the owner (Creator Hub > Development Items > Audio, or Studio's Asset Manager) to get an `rbxassetid`.

## Why swap at all

The game already has a full sound system (`src/client/SoundFx.luau`, IDs in `Config.Sounds`). The weak spots are the **stand-ins**: one Boing sound is reused, pitched up, for EggTick, BabySqueak and BabyHop, and Balloon Pop is reused for EggCrack. These are the moments SFXMint fixes best.

## Picks

Listen to each on its page first. Priority 1 is the first day's 3 free downloads.

| Priority | Config.Sounds key | Now uses | SFXMint pick | Page |
|---|---|---|---|---|
| 1 | PopSplat | Web Shoot Juicy Splat | Slime Splat (`cartoon-splat`, a page of 20 variations: pick a short wet one) | https://sfxmint.com/sounds/cartoon-splat |
| 1 | BabySqueak | Boing, pitched to 2.1x | Cartoon Squeak (`cartoon-squeak`, a page of 44 variations: pick a short, high one) | https://sfxmint.com/sounds/cartoon-squeak |
| 1 | SnackBuy (new) | Cash Register 2, pitched up | Deep Cash Register Ka-Ching 05 (`office-cash-register-05`) | https://sfxmint.com/sounds/office-cash-register-05 |
| 2 | BabyHop | Boing, pitched to 1.5x | Tight Quick Cartoon Boing 07 (`cartoon-boing-07`) | https://sfxmint.com/sounds/cartoon-boing-07 |
| 2 | EggTick | Boing, pitched to 1.7x | Tiny Cartoon Pop 26 (`cartoon-pop-26`) | https://sfxmint.com/sounds/cartoon-pop-26 |
| 2 | EggCrack | Balloon Pop, pitched up | Cork Cartoon Pop 01 (`cartoon-pop-01`) | https://sfxmint.com/sounds/cartoon-pop-01 |
| 3 | DexNew | Tier sparkle, pitched up | Soft Rewarding Success Chime 56 (`feedback-success-56`) | https://sfxmint.com/sounds/feedback-success-56 |
| 3 | WishRelease | Coin ding, slowed | Magic Poof (`cartoon-poof`, a variations page) | https://sfxmint.com/sounds/cartoon-poof |

Other packs worth a listen: [Roblox game set](https://sfxmint.com/sets/roblox-game) (16 sounds), [Casual puzzle set](https://sfxmint.com/sets/puzzle-game) (combo blip, celebration).

## How to swap one in (owner, about 2 minutes each)

1. Open the page above, listen, and click **Download** (MP3 is fine).
2. Upload it to Roblox: Creator Hub > Creations > Development Items > Audio > Upload Asset (or Studio > View > Asset Manager > Bulk Import). Audio uploads are free within Roblox's monthly quota. Wait for moderation to approve it.
3. Copy the new asset id and replace `Id` for that key in `src/shared/Config.luau`. Keep the old id in the comment line above as an alternative.
4. The stand-ins were pitched up on purpose. With a real sound, set `PlaybackSpeed = 1` and adjust `Volume` by ear.
5. Add one line under "Shipped" in `LICENSES.md`: name — sfxmint.com URL — SFXMint — CC0 1.0.
6. Playtest in Studio.
