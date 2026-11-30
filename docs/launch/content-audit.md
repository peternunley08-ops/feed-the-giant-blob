# Content-rules audit — Feed the Giant Blob

Audited 2026-11-30 against `origin/main` (d83b7c0) for the rules in `AGENTS.md` ("Content rules"). Scope: every player-visible string and asset reference in `src/`, `assets/Map/*.json` and `default.project.json`. Tests (`*.spec.luau`) and the vendored `src/server/Packages/ProfileStore.luau` are not player-visible and were skipped.

**Result: one wording fix made (item 4). Nothing else blocks publishing.** A few judgement calls are listed at the bottom for the owner.

| # | Check | Result |
| --- | --- | --- |
| 1 | Real people, brands, other games' names or characters, look-alikes | Pass. Three watch-list names below. |
| 2 | Anything sending players off-platform | Pass. |
| 3 | Anything asking players for personal info | Pass. |
| 4 | Gambling themes or wording, adult jokes | **Fixed 1 string** (`free roll`). |
| 5 | Random rewards show their odds; no paid random rewards; no Robux prompt enabled | Pass. Two gaps listed below. |
| 6 | Sound and Decal asset IDs are Roblox-made or in `LICENSES.md` | Pass. 23 sound IDs, all Roblox partner audio. No Decals. |

## 1. Real people, brands, other games or shows

- Food names (`Config.luau:496-501`, `772-808`, `1074-1077`), hat and theme names (`1139-1186`), weather names (`895-920`), preset blob-name words (`1112-1135`), baby names (`559-591`), mutation names (`486-490`), shouts (`875-880`): all generic words. No real people, no brands, no characters. No look-alikes found among the food and item names.
- Map text: `assets/Map/Plaza.model.json:32` ("The Great Gloop wakes at :20!"), `SquishPark.model.json:55` ("Squish Park!"), `Gloop.model.json:85` ("Z z z"): clean.
- `Config.luau:834` has the owner's Roblox user id and name in a **code comment** (admin list). Players never see it.
- `LICENSES.md` has no real-person, song or character entries, and none are needed: the game uses no real names, faces, voices or songs.
- Watch-list (not changed, see "Owner to decide"): `Gumball`, `Starbit`, `Gloop`.

## 2. Off-platform links or prompts

Searched `src/`, `assets/` and `default.project.json` for: `http`, `www`, `.com`, `discord`, `youtube`, `tiktok`, `twitter`, `instagram`, `twitch`, `follow me`, `subscribe`, `@handle`, `dm me`, `link in`. No player-visible hits.

- `InvitePrompt.luau:98-100` uses Roblox's own `SocialService` invite dialog. That stays on-platform.
- Roblox group and "like the game" prompts: none exist.
- Leaderboard avatars use `rbxthumb://` (`PlazaLeaderboards.client.luau:86`) and `GetUserThumbnailAsync` (`FrenzyFx.luau:102`): Roblox-made.

## 3. Personal info

- The only text box is the code box (`CodesUI.luau:33-41`, placeholder "Enter a code"). The server validates the code and the length (`RedeemCodes.luau:14-34`, `Config.luau:21-23`).
- Blob names are built from preset words only (`Config.luau:1111-1135`); shouts are presets only (`Config.luau:872-884`). No free text reaches other players.
- Nothing asks for a name, age, school, address, email or social handle.
- The only live code is `BLOBMAS` = 500 coins (`Config.luau:18-20`).

## 4. Gambling wording and adult jokes

- **Fixed:** `src/client/GloopUI.luau:176` said "earn a token and **free roll**". "Free roll" is poker slang. Now reads "earn a token and **a free prize chance**".
- Searched all strings for `bet`, `jackpot`, `casino`, `slot`, `gamble`, `wager`, `lottery`, `poker`, `roulette`, `raffle`, `loot box`, `crate`, `gacha`. No player-visible hits.
  - "slot" in `SnackStandUI.luau` and `BabiesUI.luau` means a shelf or equip slot. It is not a slot machine.
  - The "Slot Machine" sounds were already left out (`docs/research/2026-11-28-sound-ids.md`).
- No gore, adult jokes, insults or drink/drug references found.
- `BlobDex.luau:210` "Lucky Meter" is a free progress bar toward a guaranteed mutation. Not changed. See "Owner to decide".

## 5. Random rewards and odds

### Where the game uses chance

| Random reward | Free? | Odds shown in the UI | Where |
| --- | --- | --- | --- |
| POP mutations (Sparkly, Jelly, Frosty, Bubbly, Starry) | free | Yes, all six outcomes | `BlobDex.luau:124-127`; Starry odds also in the server-wide banner `MutationFx.luau:491-493`; data `Config.luau:517-524` |
| Blob baby eggs (rarity) | free | Yes, all five rarities | `BabiesUI.luau:171-179`; data `Config.luau:555-596` |
| Surprise drops (kind, and what a Gift Box holds) | free | Yes, with a "Drop odds" button | `DropsFx.luau:534-546`, `569`; data `Config.luau:1073-1086` |
| Snack Stand stock (special per slot) | free (coins only) | Yes, behind the `?` button, totals 100% | `SnackStandUI.luau:249`, `273-293`, `449`; data `Config.luau:769-815` |
| Great Gloop POP prizes | free | Yes, "10% Gloop Earmuffs · 5% Gloop Puddle theme · 85% nothing" | `GloopUI.luau:180-181`, `GloopMath.luau:125-134`; data `Config.luau:1014-1017` |
| Super Bite (10% chance of x2 growth on a bite) | free | Yes, but only on the Party Room help card | `SuperBite.luau:13-18`, shown at `InvitePrompt.luau:186` |
| Sky Snacks weather (which weather comes next) | free | **No** | `WeatherMath.luau:11-18`; data `Config.luau:893-926` |

Everything else in the game is deterministic: Daily gift (`Config.luau:665`), Advent doors (`1204-1240`), cookie and cocoa stalls (`VillageStalls.luau:100-143`), baby gift (`BabyGift.luau`, coins only), referral rewards, weekly limited item, Big Bang, Nibblet crumb bag.

### Paid random rewards: none

- `PurchaseConfig.luau:5-19`: every product, pass and theme id is `0`.
- `StoreUI.luau:135-142` returns before building anything when all passes and products are `0`; `StoreUI.luau:157` skips any single zero id. So no purchase prompt is ever created.
- `MarketplaceService` is used in `StoreUI.luau` (prompts, gated above) and `Purchases.luau` (receipt handler and ownership checks). `Shop.luau:18-47` registers a product only when its id is not `0`. `Purchases.RegisterProduct` rejects non-positive ids (`Purchases.luau:27-31`).
- Robux wardrobe themes `Galaxy` and `Sunset` (`Config.luau:1164`, `1170`) point at zero ids and show "(soon)" (`WardrobeUI.luau:258-260`). Nothing to buy.
- Badges: all `0` (`Config.luau:657-663`), so the server skips awarding them. Badge names and text live in Creator Hub, not in the repo.
- Mutations and Gloop prizes are documented as never sold (`Config.luau:515`, `PlayerData.luau:74`, `GloopRewards.luau:3`).

## 6. Asset IDs (sounds, decals, images)

- **Decals / Textures / Meshes / Images:** none by asset id. Particles use the built-in `rbxasset://textures/particles/*.dds` (`Pressure.luau:77`, `SuperBite.luau:31`, `DropsFx.luau:41`, `NibbletFx.luau:116`, `SnackStandUI.luau:191`, `VillageTreeFx.luau:137`, `WeatherFx.luau:94`). The map is plain Parts and SpecialMesh spheres. Fonts are Roblox's built-in fonts.
- **Sounds (23 IDs):** `Config.luau:104-259` (effects), `272-281` (6 music tracks), `1275` (fireplace). Each was checked against Roblox's public asset-details API on 2026-11-30. All are Audio, public domain, not for sale, and made by **ProSoundEffects** or **APMOfficial**, which are Roblox's licensed partner libraries.
  - 22 IDs are listed with checks in `docs/research/2026-11-28-sound-ids.md`.
  - `9112780193` (Fireplace Constant Burning Flame 1, ProSoundEffects, `Config.luau:1275`) was **not in that doc**. It is the same library, so the blanket `LICENSES.md` entry covers it. `LICENSES.md` now names it.
  - Per `LICENSES.md`, these may only be used inside Roblox. Do not put them in an off-platform trailer.
- **Not Roblox-made and not in LICENSES.md:** none.

## Owner to decide (nothing changed)

1. **Sky Snacks weather odds are not shown.** Which weather comes next is random (40 / 25 / 25 / 10 percent, `Config.luau:893-926`). It is a server-wide event, not a per-player prize, so I left it. If you want the strictest reading of "every chance reward shows odds", add the four percentages to the weather banner or an info button.
2. **Super Bite odds are only on the Party Room help card** (`InvitePrompt.luau:186`), which players reach through the small `?` on the invite panel. The odds are shown, but hard to find. Consider also putting `SuperBite.HelpText()` in the Blob-Dex panel next to the mutation odds.
3. **Name look-alikes (low risk).**
   - `Gumball` (uncommon baby, `Config.luau:567`) is also the name of a cartoon character.
   - `Starbit` (epic baby, `Config.luau:583`) is close to Mario Galaxy's "Star Bits".
   - `Gloop` (Great Gloop, Gloop Squad, Gloop Earmuffs) is close to Augustus Gloop from Charlie and the Chocolate Factory. It is also a common word.
   - If you want zero risk, rename them (for example `Gummy`, `Starlet`, `Goo`). Renaming `Gloop` touches many files, so I did not do it.
4. **`Lucky Meter` wording** (`BlobDex.luau:210`) is fine as a free "pity" bar. Rename to "Mutation Meter" if you want to avoid any luck language.
5. **"You won the ..."** (`GloopUI.luau:297`) is shown when a Gloop helper gets a chance prize. Fine for a free cosmetic. "You got the ..." is the safer wording if you want it.
6. **`(soon)` on Galaxy and Sunset themes** hints at paid items later. Harmless today. Remove the label if you never plan to sell them.
7. **Creator Hub items are outside the repo** and still need a human check before publishing: badge names and icons, the game icon and thumbnails (`docs/launch/store-page.md`), the experience description, and the content-maturity questionnaire.

## How this was checked

- Pulled every multi-word string literal out of `src/` with a script and read them, then read `Config.luau` end to end for single-word names, codes, odds and IDs.
- Grepped for off-platform, gambling, adult and brand wording, `MarketplaceService`, `Robux`, `BadgeService`, text inputs, and every `Random` call on server and shared code, to find each chance reward.
- Looked up each sound ID on Roblox's public asset-details API.
- Did **not** run the game, listen to the sounds, or check Creator Hub settings.
