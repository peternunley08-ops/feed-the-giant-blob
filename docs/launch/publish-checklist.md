# Publish checklist — Feed the Giant Blob

Steps **only Pete can do** in Roblox Studio and Creator Hub. Do them in order. The game has **no paid products** on main (`PurchaseConfig` IDs are `0`) — leave monetization off.

---

## 1. Ship the right build from Studio

1. Open the **feed-the-giant-blob** project in Roblox Studio on your machine (`Documents\feed-the-giant-blob`).
2. Start **Rojo** and connect the Rojo plugin (your usual setup), or open `builds/feed-the-giant-blob-MAIN.rbxl` from the studio repo.
3. Confirm you are on the **main** branch commit you intend to publish (merge PRs first if needed).
4. In Studio: **File → Publish to Roblox** (or *Publish to Roblox As…* only if creating a new experience — otherwise publish to the **existing** experience).
5. Wait for upload to finish; note the place version in Creator Hub.

---

## 2. Experience settings (Creator Hub)

Open [Creator Hub](https://create.roblox.com) → **Creations** → **Feed the Giant Blob** → **Configure** / **Settings**.

| Setting | What to set |
| --- | --- |
| **Name** | `Feed the Giant Blob` (or chosen title from [store-page.md](./store-page.md)) |
| **Description** | Paste from [store-page.md](./store-page.md) |
| **Genre** | Simulation (and tags as listed in store-page) |
| **Max players** | **8** (one per plot — `PlotsPerServer = 8`; never higher) |
| **Devices** | Computer, Phone, Tablet, Console — all on |
| **Private servers** | **Allow private servers: OFF** (unless you have a specific reason) |
| **Chat** | Enable in-experience chat appropriate for all-ages; set chat filtering/moderation per your studio policy |

---

## 3. Content maturity and questionnaire

1. Complete the **Experience Questionnaire** honestly (cartoon feeding, mild “pop” effects, no gore).
2. Set **Content maturity** to match the questionnaire result (expect low / all-ages friendly).
3. Save changes.

---

## 4. DataStores and API access

Saving uses ProfileStore / DataStores from live servers.

1. Live servers reach DataStores automatically once the experience is published — nothing to switch on for players. **Enable Studio access to API services** (Game Settings → Security) only matters for testing saves inside Studio.
2. If prompted for **ID verification** to publish or enable certain APIs, complete Roblox account verification first.
3. After first live test, confirm players retain coins, tier, and Blob-Dex progress after rejoin.

---

## 5. Monetization — leave off

1. **Do not** create or link game passes / dev products for this launch (`DoubleCoins`, `AutoThrower`, `SnackStorm`, `CoinPile`, themes — all disabled in code).
2. In Creator Hub **Monetization**, ensure no products are attached to the experience (or leave storefront empty).
3. In-game shop UI should hide zero-ID items (verify in a live test).

---

## 6. Icon and thumbnails

1. Upload icon: `game-studio\art\icons\feed-the-giant-blob-v4.png` (see [store-page.md](./store-page.md)).
2. Upload 3–5 thumbnails from `game-studio\art\thumbnails\feed-the-giant-blob-*.png` or fresh Studio shots per store-page shot list.
3. Order thumbnails with the strongest hook first (feed / POP).

---

## 7. Private test with a friend

1. Set experience visibility to **Private** (or **Friends & followers** / unlisted test — your choice).
2. Invite a friend (or second account) into the same server.
3. Run the **smoke test** below on a **live** server (not Studio solo Play).
4. Fix any blockers on a branch before going public.

---

## 8. Go public

1. When smoke tests pass, switch visibility **Private → Public**.
2. Double-check description, icon, and genre on the live store page.
3. Optional: post one short clip of a POP for social — no off-platform links inside the game itself.

---

## Smoke test before going public (8–10 clicks)

Run on a **published live server** with saves enabled:

1. **Join fresh** — spawn on your plot, tutorial hints appear, throw apples with click/tap/mobile THROW button.
2. **First POP** — fill the bar, use the POP prompt, confirm coin payout and tier-up to Blue (or next tier).
3. **Upgrades** — open upgrades, buy Burger (and one Fast Arm level if affordable), throws feel faster.
4. **Blob-Dex** — open the dex UI; locked/unlocked cells and mutation rows display without errors.
5. **Daily gift** — claim daily streak reward if the card appears; coins increase.
6. **Friend feed** — with a second player, throw at each other’s blobs; helper earns partial coins.
7. **Snack Stand** — buy a restocked special if affordable; buff applies to throws or coins.
8. **Surprise drop** — stand on plot while filling; grab a falling coin bag or snack pile (walk or tap).
9. **Great Gloop** — when the plaza giant wakes (or use admin wake in Studio test only), throw with others; POP or nap reward fires.
10. **Rejoin save** — leave and rejoin; coins, tier, food/arm level, and dex progress persist.

Pass = no data loss, no soft-lock, no purchase prompts for Robux.

---

## Quick reference

- Store copy: [store-page.md](./store-page.md)
- Game spec: [../SPEC.md](../SPEC.md)
- Studio icon path: `C:\Users\peter\Documents\game-studio\art\icons\feed-the-giant-blob-v4.png`