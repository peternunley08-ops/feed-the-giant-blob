# Spec: Feed the Giant Blob

**Pitch:** Throw food into your blob's mouth until it's as big as a skyscraper, then POP it for a shower of coins and a rarer blob.
**The one twist:** **The Pop.** Growing is the build-up and the pop is the payoff. Every pop rains coins on everyone nearby and unlocks a new, rarer blob. That makes it a rebirth without losing your stuff.
**5-second hook (icon):** A huge goofy green blob filling the frame, mouth wide open, tongue out, huge eyes. Pizza, burgers and donuts fly into its mouth. A tiny avatar at the bottom throws a burger. Text: "FEED IT!"

## Core loop
- **30 seconds:** Click/tap to throw food → the blob chomps and gets visibly bigger → +coins on every hit → buy better food (Apple → Burger → Pizza…) → throw faster.
- **10 minutes:** Grow the blob to skyscraper size → press POP → confetti + coin rain → a new rarer blob (Green → Blue → Pink → Gold → Galaxy → Rainbow) with a higher coin multiplier → friends throw at your blob to help.

## First 60 seconds (tutorial finishes in about 35 s)
1. (0 s) Spawn on your plot facing your small blob. "Click to feed your blob!" (a big THROW button on mobile).
2. (~3 s) Each hit gives chomp + wobble + "+1". The bar fills toward POP: "Keep feeding: 14/20".
3. (~13 s) After 20 Apples the blob is FULL: "Click POP!" (~25 s) The first POP pays 75 coins.
4. (~32 s) The arrow points at Upgrades: "Buy Burger in Upgrades!" Then "Friends can feed your blob too!" Tutorial done and saved.

## MVP scope (7–10 days, 6–7 realistic)
- 8 plots per server, one blob each, 6 blob tiers, 6 foods, 5 Fast Arm levels.
- Throw (server-checked), grow, pop with coin rain, friends feeding your blob (helpers earn coins too).
- 7-day daily streak, in-server leaderboard (Pops + Coins), a Blob-dex screen of tiers you've unlocked.
- 2 gamepasses, 2 dev products. Saving through the kit's PlayerData.

**CUT (not in v1):** server-wide Mega Blob event, blob hats/skins shop, pets, reset-style rebirth, global leaderboard, trading, blob battles, custom food physics (the hit is decided on the server and the food arc is visual only), more than 6 tiers.

## Config.luau starting numbers
| Key | Value | Why |
|---|---|---|
| `StartingCash` | 0 | Apple is free, so the first upgrade comes in about 30 s. |
| `PlotsPerServer` | 8 | Matches the server size and room for friends. |
| `Foods` (id, mass, coins, cost) | Apple (1, 1, 0) · Burger (3, 3, 60) · Pizza (8, 8, 600) · Cake (20, 20, 4000) · Rainbow Donut (50, 50, 20000) · Galaxy Sundae (120, 120, 120000) | Each step is about 2.5–3x stronger. The first POP (20 Apples) pays for the Burger; each later tier pays for the next food plus about one arm level. |
| `ArmCooldowns` / `ArmCosts` | {0.5, 0.42, 0.35, 0.3, 0.25} s / {0, 100, 800, 5000, 30000} | Throw rate goes from 2/s to 4/s. A second upgrade track, never reset. |
| `BlobTiers` | Green, Blue, Pink, Gold, Galaxy, Rainbow | A collection to chase. Rainbow keeps popping forever in v1. |
| `PopMassByTier` | 20, 300, 2.5k, 15k, 80k, 400k | The pop ladder. 20 Apples for the first POP (~10 s of throwing), then each pop takes longer; Rainbow repeats. |
| `TierCoinBonus` | 0.5 | Coin multiplier = 1 + 0.5 × tier, which makes popping feel worth it. |
| `PopPayoutByTier` | 75, 600, 5k, 30k, 160k, 800k | Fixed coins per POP, the big coin moment. The first pays for the Burger (60). |
| `PopBarCountMaxTier` | 1 | Tier 1 shows the bar as "14/20"; higher tiers show a percent. |
| `PopSplashShare` / `PopSplashRadius` | 0.05 / 80 studs | Everyone near a pop gets 5%, so kids crowd around pops. |
| `BlobBaseSize` / `MaxScaleByTier` | 6 studs / 4, 7, 9, 11, 13, 14 | Height when full, per tier: 24 studs for Green (each Apple +15%), up to 84 studs for Rainbow. |
| `FeedRange` / `AimConeDegrees` | 60 studs / 35 | Server hit check that's generous enough for kids, but no feeding from across the map. |
| `CooldownTolerance` | 0.05 s | Allows for network jitter in the server cooldown check. |
| `HelperCoinShare` | 0.5 | Feeding a friend's blob pays you half and gives them the mass. |
| `SnackStormSeconds` / `SnackStormMassMultiplier` | 60 / 3 | A short, loud boost with a visible growth spurt. |
| `CoinPileIncomeSeconds` | 300 | 5 min of your best click income, so it scales with progress. |
| `AutoThrowRequiresOnPlot` | true | The Auto-Thrower pass only works while you stand on your own plot (no AFK farming far away). |
| `DailyRewards` | {100, 250, 500, 1000, 2000, 4000, 8000} | 7-day streak; resets after 48 h without a claim. |

## Monetization v1 (no paid random items)
| Type | Name | Price | What it does | Fairness |
|---|---|---|---|---|
| Gamepass | 2x Coins | 249 R$ | Double coins from hits and pops. | No PvP in this game, so it can't hurt other kids. |
| Gamepass | Auto-Thrower | 149 R$ | Throws for you at your normal rate while on your plot. | Same speed as clicking. Convenience only. |
| Dev product | Snack Storm | 29 R$ | 60 s of triple-mass throws. | Own blob only. |
| Dev product | Coin Pile | 19 R$ | 5 min of your best click income. | Own progress only. |
Blob hats or skins sold as random "mystery" items are CUT. If added in v1.1: show odds before purchase and hide them when `PolicyService:GetPolicyInfoForPlayerAsync().ArePaidRandomItemsRestricted` is true.

## Retention hooks (v1 only)
Pop as a rebirth (new blob + multiplier, nothing lost), Blob-dex collection (6 tiers), 7-day daily streak, Pops leaderboard, friend co-op (helpers earn). The Mega Blob event and hats come in v1.1.

## Clip-ability (TikTok/Shorts)
1. **The POP:** a skyscraper-sized blob wobbles, then explodes into confetti while coins rain on the whole server.
2. A whole server of kids throwing pizzas into one blob's mouth during a Snack Storm.
3. A timelapse of a tiny blob growing until it towers over the map, or a blob that finally pops on the last donut.

## Risks + content-rule check
- **Lowest technical risk** (no PvP, no character physics). The main risk is a shallow loop, which the pop pacing fixes: tune `PopMassByTier` first if average session is under 12 min.
- **Exploits:** the server decides every hit. It checks the cooldown, range and aim cone, and works out mass/coins from the saved food level. The client never sends amounts. Auto-throw is a server loop, not a client one.
- **Trend dependency:** "Throw Food For Animals" made feeding hot. Our blob is an original character, so we never copy their animals, art or name.
- **Content:** an original blob (no existing mascots), generic food with no brand logos (no real burger/pizza chains), a cartoon "pop" with confetti and no gross-out gore. No off-platform links, no personal-info prompts.

## Fortnite (UEFN) port note
Item Granter (a throwable item as "food") · Prop Manipulator on the blob prop (each damage event counts as a feed) · a small Verse device to scale the blob prop and trigger the pop · VFX Spawner (pop confetti) · Score Manager + HUD Message (coins, progress) · Button + Conditional Button (food and arm upgrades) · Player Spawn Pad per plot. Throw Food For Animals already proves the format works on Fortnite.

## Shared contract (lets issues run in parallel)
- **Currency** stays `Cash` inside the code (kit `PlayerData.AddCash`). The UI labels it "Coins". To spend: check the balance, then `AddCash(player, -cost)`, with no yield in between.
- **RemoteNames** (`RemoteGuard.On`): `Throw` (6/s; `ownerUserId` int + `aim` unit Vector3), `BuyFood` (2/s, no args, next level), `BuyArm` (2/s, no args), `SetAutoThrow` (1/s, bool), `ClaimDaily` (1/s), `TutorialDone` (1/s). The server fires `FoodThrown` (thrower, owner, foodId) to all, throttled, for visuals. **Pop** is a server-side ProximityPrompt on your own plot.
- **Attributes:** Player `Mass`, `PopMass`, `Tier`, `FoodLevel`, `ArmLevel`, `Pops`, `SnackStormEndsAt`, `AutoThrow`, `DailyReady`. Blob model `OwnerUserId`, `Scale`, `ReadyToPop`.
- **Saved data:** `Tier`, `Mass`, `FoodLevel`, `ArmLevel`, `Pops`, `TiersUnlocked`, `SnackStormEndsAt`, `AutoThrow`, `DailyStreak`, `LastDailyClaim`, `TutorialDone`.
- **Map** in `assets/Map/` as Rojo `.model.json` files (synced to `Workspace.Map`). Tags: `Plot` (attribute `Index`), `BlobAnchor`, `PopButton`, `PlotSpawn`. The blob template (sphere + face + mouth) lives in the map's `Templates` folder.

## Issue breakdown (build order)
| # | Title | Owner | Files it may touch | Acceptance criteria | Depends on |
|---|---|---|---|---|---|
| 1 | Game foundation: config, remotes, data template, wiring | codex | `src/shared/Config.luau`, `src/shared/RemoteNames.luau`, `src/shared/PurchaseConfig.luau`, `src/server/PlayerData.luau` (template table only), `src/server/Main.server.luau`, `src/client/Main.client.luau`, plus empty stubs for every module in #3–#8 | All Config keys exist. IDs are 0 and the code hides them. The kit's starter income loop is removed. Zero errors on Play. Saving and loading works. | none (the template already has saving, RemoteGuard and Purchases) |
| 2 | Map: 8 plots + blob template | cursor | `assets/Map/**` (Rojo `.model.json`), `default.project.json` (add Workspace.Map only) | 8 tagged plots with an anchor, pop button and spawn. A goofy blob template with a mouth. A pop-size (84-stud) blob doesn't clip into its neighbors. | none (parallel with #1) |
| 3 | Blobs: grow, tiers, pop | codex | `src/server/Blobs.luau`, `src/shared/BlobMath.luau` | Spawns your blob on join. `Blobs.AddMass(owner, mass)` scales it smoothly. Mass caps at PopMass and sets `ReadyToPop`. The pop prompt pays the payout + 5% splash, moves up a tier, and saves. `BlobMath` is pure functions (pop mass, scale, payouts, coin multiplier). | 1, 2 |
| 4 | Feeding: throw check, coins, upgrades, auto-throw | codex | `src/server/Feeding.luau` | `Throw` is accepted only within cooldown + tolerance, range and aim cone. Mass goes to the blob owner, coins to the thrower (50% if helping). `BuyFood`/`BuyArm` follow the cost tables. The auto-throw server loop runs only for pass owners standing on their own plot. Broadcasts `FoodThrown`. | 3 |
| 5 | Throwing feel | cursor | `src/client/ThrowController.luau`, `src/client/FoodFx.luau` | Click, tap and a mobile THROW button fire `Throw` no faster than the cooldown. A food arc flies into the mouth, then chomp + wobble. Other players' throws show from `FoodThrown`. | 1 (contract); integration after 4 |
| 6 | HUD, upgrades, pop show | cursor | `src/client/HudController.luau`, `src/client/UpgradeUI.luau`, `src/client/PopFx.luau` | Coins, progress-to-POP bar, food/arm upgrade buttons with costs, a "READY TO POP!" pulse, a pop explosion + confetti + coin rain. Works on a phone-size screen. | 1; integration after 3–4 |
| 7 | Shop, passes, daily streak | codex | `src/server/Shop.luau`, `src/server/Rewards.luau` | Uses `Purchases.RegisterProduct` / `OwnsPass`. Snack Storm is saved as `SnackStormEndsAt` and survives a rejoin. The Coin Pile amount comes from `BlobMath`. The 2x pass applies right after a mid-game buy. The daily streak resets after 48 h. | 1, 4 |
| 8 | Tutorial, store UI, Blob-dex | cursor | `src/client/Tutorial.luau`, `src/client/StoreUI.luau`, `src/client/BlobDex.luau` | The 4-step tutorial is under 30 s and shows once. The store hides any ID that is 0. The Auto-Thrower toggle calls `SetAutoThrow`. The Blob-dex shows unlocked and locked tiers. | 5, 6, 7 |

Parallel lanes: once #1 is merged, codex runs 3 → 4 → 7 while cursor runs 2 → 5 → 6 → 8. No file is in two issues.
