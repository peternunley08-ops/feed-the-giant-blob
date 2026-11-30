# Roblox store page — Feed the Giant Blob

Copy each block below into Creator Hub when you publish. Numbers and features match `origin/main` (no paid products enabled).

---

## Title (pick one, ≤ 50 characters)

**Primary:** `Feed the Giant Blob` (19 chars)

**Alternate A:** `Feed the Giant Blob!` (20 chars)

**Alternate B:** `Grow Your Blob & POP!` (21 chars)

---

## Description (≤ 1000 characters)

**Character count:** ~680 (well under the limit)

```
Throw snacks into your goofy giant blob until it towers over your plot — then hit POP for confetti, coin rain, and a rarer blob tier!

• Click or tap to throw food, upgrade snacks and throw speed, and watch your blob grow with every chomp
• The POP — grow sky-high, burst for huge coin payouts, and climb Green → Blue → Pink → Gold → Galaxy → Rainbow
• Blob-Dex — collect tier and mutation combos, earn wardrobe rewards, and chase Sparkly, Jelly, and more POP styles
• Daily gift streak — claim growing coin rewards each day you return
• Friends can feed your blob (and you can help theirs) for bonus coins and feeding frenzies
• Plaza events — team up for the Great Gloop, catch Sky Snack weather, grab surprise drops, hatch blob babies, and more
• Blobmas Village and a daily advent calendar — coming with the Blobmas update

Friendly, all-ages cartoon fun. Jump in, feed your blob, and see how big the next POP can get!
```

---

## Genre and tags

| Field | Suggestion |
| --- | --- |
| **Genre** | Simulation (secondary feel: Adventure / Casual) |
| **Suggested tags** | feeding, simulator, cozy, collection, friends, blob, casual, family-friendly |
| **Max players** | **8** — must match `PlotsPerServer = 8` in Config. A 9th player would have no plot. |
| **Devices** | Computer, Phone, Tablet, Console (enable all supported platforms in experience settings) |

---

## Icon

Use the approved game icon from the studio art repo:

- **Recommended:** `C:\Users\peter\Documents\game-studio\art\icons\feed-the-giant-blob-v4.png`
- **Alternate:** `C:\Users\peter\Documents\game-studio\art\icons\feed-the-giant-blob-v2.png` (earlier pick noted in studio STATUS)

Upload as the experience icon in Creator Hub → your experience → Thumbnail / Icon.

---

## Thumbnail images (existing art)

These 16:9 thumbnails already exist in the studio repo — upload them as store thumbnails, or re-render in Studio to match the current map:

| File | Use |
| --- | --- |
| `C:\Users\peter\Documents\game-studio\art\thumbnails\feed-the-giant-blob-pop.png` | POP moment / coin rain |
| `C:\Users\peter\Documents\game-studio\art\thumbnails\feed-the-giant-blob-grow.png` | Blob growing on plot |
| `C:\Users\peter\Documents\game-studio\art\thumbnails\feed-the-giant-blob-feast.png` | Saturday Giant Feast / party vibe |
| `C:\Users\peter\Documents\game-studio\art\thumbnails\feed-the-giant-blob-gloop.png` | Great Gloop plaza event |
| `C:\Users\peter\Documents\game-studio\art\thumbnails\feed-the-giant-blob-away.png` | Welcome-back / offline growth hook |

---

## Thumbnail shot ideas (Studio capture)

If you shoot fresh thumbnails in Studio, frame these scenes (text overlay ≤ 4 words):

1. **“FEED IT!”** — Low angle at the player’s green blob, mouth open, burger mid-air. Tight on blob face; tiny avatar at bottom throwing.
2. **“READY TO POP!”** — Full blob trembling at max size, progress bar glowing, POP prompt visible. Slight dutch angle for drama.
3. **“COIN RAIN!”** — Wide shot mid-POP: confetti, floating coins, neighbors on nearby plots. Camera pulled back to show scale.
4. **“BLOB-DEX”** — UI open on the mutation grid with a few cells filled and a shiny reward hat preview. Straight-on UI crop, blob blurred behind.
5. **“FEED THE GLOOP!”** — Plaza Great Gloop awake with throwers in a ring. Elevated camera behind the giant mouth, leaderboard readable if possible.

---

## Store copy rules (already applied above)

- All-ages, original blob character, generic food (no brand logos).
- No off-platform links or personal-info asks in the description.
- No Robux purchases mentioned — `PurchaseConfig` IDs are `0` on main; monetization stays off for launch.

---

## Roblox badges to create (Creator Hub → Badges)

Create each badge with original all-ages art, then paste the badge ID into `Config.Badges` in [`src/shared/Config.luau`](../../src/shared/Config.luau) using the key below. Leave a key at `0` until the badge exists; the server skips it silently.

| Suggested badge name | Description (all-ages) | `Config.Badges` key |
| --- | --- | --- |
| POP! | You made your blob POP for the first time. | `FirstPop` |
| Century POPs | Your blob has POPped one hundred times. | `Pop100` |
| Tier Tour Complete | You unlocked every blob color tier. | `AllTiers` |
| Row Ruler | You claimed a full Blob-Dex row reward. | `DexRowClaimed` |
| Streak Star | You claimed your day-seven daily gift streak. | `StreakDay7` |