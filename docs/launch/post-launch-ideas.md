# Post-launch ideas — Feed the Giant Blob

Ranked backlog for **after** the first public publish on `origin/main`. Builds on what ships today: six blob tiers, POP mutations (with odds shown on Surprise Drops; mutations are never sold), Blob-Dex rows and columns with wardrobe hats and plot themes, daily streak with day-7 `StreakStar` hat, boosts chip, Giant Feast / LiveOps weekly clock, Great Gloop plaza, snack stand, blob babies, wardrobe, in-platform invite rewards (`BuddyCap` / `BuddyBurger` milestone), plot leaderboards on branches merging soon, and Blobmas client decor (full village on feature branches).

**How to read each row:** pitch · **helps** (retention / virality / session length) · **size** S/M/L · **owner** = Roblox Creator Hub or account steps only Pete can do.

---

## First-week update plan (days 1–7 after go-public)

| Day | Ship | Why |
| --- | --- | --- |
| 1 | **Hotfix window only** — watch live errors, tune `PopMassGrowth` if average session &lt; 12 min (SPEC) | Players bounce if the first POP takes too long |
| 2 | Merge **plaza lifetime leaderboards** if not on live yet; bump `LiveOps.Version`, refresh `WhatsNew` | Social proof and “who’s winning” hooks discovery |
| 3 | **Roblox Badges** (first 3–4 from list below) wired to existing save fields (`Pops`, `TiersUnlocked`, Dex claims) | Free achievements; shows on profile; no new gameplay |
| 4 | **Redeem codes v1** — one Creator Hub code → server-validated wardrobe hat or coin bundle (rate-limited remote) | Influencer / friend servers without off-platform links |
| 5 | **Referrer bonus** — when a joiner's `ReferralRewarded` is true, also grant inviter a small coin drip or one Gloop Token (cap per day) | Completes M8 loop; still uses `SocialService` invite only |
| 6 | **Weekly Limited Blob skin** — one plot theme or mouth sticker, server-wide `Config` schedule, **not** random Robux | FOMO; reuses wardrobe pipeline |
| 7 | Publish **Blobmas Village + advent** branch if ready; else “Coming soon” sign only | Seasonal spike; decor already partly in client |

After week 1, follow the ranked backlog below in order unless analytics say otherwise.

---

## Ranked backlog

### Tier A — high impact, reuse existing systems

| # | Idea | Helps | Size | Owner / notes |
| --- | --- | --- | --- | --- |
| 1 | **Achievement badges (see list)** | Retention, virality (profile flex) | M | **Owner:** create each badge in Creator Hub; hook `BadgeService:AwardBadge` on server milestones |
| 2 | **Redeem codes** (typed in settings; server checks hash list in Config; one use per player per code) | Virality | M | **Owner:** create codes in Creator Hub if using official promo API; otherwise in-game codes only |
| 3 | **Inviter thank-you** (coins or tokens when referred friend finishes tutorial / first POP) | Virality, retention | S | Code only; invite UI already platform-native |
| 4 | **Weekly Limited Blob** (rotating `Wardrobe` theme or hat, “ends Saturday 9am PT” on `UpdateSign`) | Retention, session length | M | Align with `Schedule.NextWeekly` and Giant Feast |
| 5 | **“What’s new” every Saturday** | Retention | S | Already in LiveOps; discipline on copy + `ReleasedOn` |
| 6 | **Merge Blobmas Village + daily advent** | Session length, retention | L | **Owner:** publish place with village map; tune dates in Config |
| 7 | **Lifetime + weekly leaderboards in plaza** | Virality, session length | M | Ordered DataStores; no PII beyond Roblox name |
| 8 | **Enable monetization** (2x coins pass, Snack Storm, themes from `PurchaseConfig` when IDs set) | Retention (whales) | M | **Owner decision — off at launch (no Robux for now).** If turned on later: create passes/products in Hub, paste IDs; any paid random reward must show odds |
| 9 | **Buddy Burger referral milestone** | Virality | S | Grant food item when Config marks milestone; already stubbed in Referrals |
| 10 | **Mega POP schedule** (rare server-wide event using `MegaPop` math) | Virality, session length | L | Server announce + confetti; no off-platform promo |

### Tier B — seasonal and collection depth

| # | Idea | Helps | Size | Owner / notes |
| --- | --- | --- | --- | --- |
| 11 | **New Year “Blob Drop”** (fireworks client FX, 2× daily gift on Jan 1 only) | Retention | S | Time-gated in `Schedule`; Pacific time |
| 12 | **Valentine’s “Heart Jelly”** mutation column or limited hat | Session length, retention | M | New Dex column reward; mutation odds in Config (must sum to 100) |
| 13 | **Spring “Rainbow Picnic” Feast skin** | Session length | S | Feast mass multiplier unchanged; decor only |
| 14 | **Easter egg hunt** (hidden touch prompts on plaza, wardrobe prize) | Session length | M | No candy gambling; fixed rewards |
| 15 | **Summer “Sky Snack” weather week** | Session length | S | Extend existing `Weather` module |
| 16 | **Back-to-school streak saver sale** (one extra weekly saver from a login quest, not Robux) | Retention | S | Uses `DailyWeeklySavers` |
| 17 | **Halloween “Spooky POP”** (Frosty mutation rate up for one week; show odds in UI) | Retention | M | Config-only odds tweak + banner |
| 18 | **Blobmas return next December** | Retention | M | Reuse village assets; new advent grid |

### Tier C — social and co-op (in-experience only)

| # | Idea | Helps | Size | Owner / notes |
| --- | --- | --- | --- | --- |
| 19 | **Plot party bonus** (3+ friends on server → +5% helper coins) | Virality, session length | M | Count friends via `Player:IsFriendsWith`; no external chat |
| 20 | **Twin POP spotlight** (extend `TwinPopWindowSeconds` event with plaza shout) | Virality | S | Server `Shouts` module |
| 21 | **Feeding Frenzy leaderboard board** | Session length | S | UI for existing frenzy logic |
| 22 | **Blob baby gift** (hatch on a friend’s plot once per day) | Retention | M | Server validates friendship |
| 23 | **Great Gloop “squad” chip** (show friends’ contribution %) | Session length | S | Client reads `GloopTopJson` |

### Tier D — longer bets (v1.2+)

| # | Idea | Helps | Size | Owner / notes |
| --- | --- | --- | --- | --- |
| 24 | **New tier 7 “Cosmic”** | Session length | L | BlobMath + Dex grid expansion |
| 25 | **Snack stand player orders** (serve friends’ plots) | Session length | L | Economy risk — tune carefully |
| 26 | **Living blob moods** (more moods = more reasons to visit) | Retention | M | `BlobMood` already exists |
| 27 | **Private server template for creators** | Virality | M | **Owner:** enable private servers only if abuse-reviewed |
| 28 | **Low-end mobile preset** (quality settings chip) | Retention | M | Performance branch patterns |

---

## Roblox badges — suggested launch set

Create in **Creator Hub → Badges** (icons all-ages, original art). Server awards once when condition is met (idempotent).

| Badge name | Unlock condition (server) |
| --- | --- |
| First Chomp | First successful throw lands |
| POP! | First POP |
| Sky Snacker | Reach Burger food level |
| Tier Tour | Unlock Blue tier |
| Rainbow Chef | Unlock Rainbow tier |
| Mutation Master | Unlock all six mutation types in Dex |
| Row Ruler | Claim one full Dex row reward |
| Column Captain | Claim one full Dex column reward |
| Streak Star | Claim day 7 daily (matches `StreakStar` hat) |
| Buddy Builder | `ReferralRewarded` true (joined via invite) |
| Gloop Hero | Hit `MinHits` on a Great Gloop round |
| Feast Fan | Play during an active Giant Feast |
| Baby Sitter | Hatch first blob baby |
| Wardrobe Wow | Own 10 wardrobe items |
| Plaza Legend | Top 3 on weekly leaderboard (when live) |

**Owner:** upload badge images, set names/descriptions (no off-platform URLs), copy badge IDs into `Config` or a small `Badges.luau` module.

---

## Redeem codes (design rules)

- Entered in **Settings** or **Store**; one `RedeemCode` remote, rate-limited like other remotes.
- Server maps code → reward (coins capped by tier, or a specific wardrobe id).
- Track `RedeemedCodes` in ProfileStore; reject duplicates and expired codes.
- Codes are **short, kid-friendly strings** (e.g. `BLOBFEAST`, `GLOOPWIN`) — rotate after events.
- **Never** ask for email, age, or real name. **Never** point to Discord/YouTube in the UI.
- Paid random rewards stay **out of codes**; if ever added, show odds before grant (same as Surprise Drops).

**Owner:** for official Roblox promotional codes, use Creator Hub tools; for custom strings, only code + publish.

---

## Weekly limited blobs (recipe)

1. Pick one **wardrobe theme** or **hat** not sold for Robux.
2. Add `LimitedBlob` table: `Id`, `StartsAt`, `EndsAt` (UTC), `Label` for HUD.
3. On join, if now in window and not owned, show “Limited this week!” on wardrobe card; grant only through normal unlock paths (coins, event, or code).
4. Announce in `LiveOps.WhatsNew` and Saturday Feast banner.
5. After expiry, item stays owned; no longer obtainable (collection flex).

---

## Seasonal events after Christmas

| Window | Event | Reward style |
| --- | --- | --- |
| Dec 26 – Jan 2 | **New Year Blob Drop** | Plaza fireworks (client), +daily coins on Jan 1 |
| Feb 10 – Feb 16 | **Valentine Snack Swap** | Heart-themed hat; helper coin bonus with friends |
| Mar (2 weeks) | **Spring Sprout** | New baby blob palette (free hatch odds in Config, labeled) |
| Apr (Easter week) | **Egg Hunt** | Touch collectibles → wardrobe |
| Oct (1 week) | **Spooky POP** | Frosty odds ↑; odds panel updated |
| Dec | **Blobmas** | Village + advent (feature branches) |

All rewards are **direct** or use **visible odds** (mutations, Gloop prizes, surprise drops). No real-money gambling themes.

---

## Social features guardrails

- **Done today:** `SocialService:PromptGameInvite`, referral wardrobe rewards, helper coin share, twin POP bonus, plot visits.
- **Next:** inviter payout, party bonus, baby gift — all use Roblox friendship APIs only.
- **Never:** custom friend codes off-platform, “follow our server” text, or chat bots asking for personal info.

---

## Content and compliance (always)

- Original blob and food only; no branded chains or copied characters.
- All-ages cartoon pops; no gore.
- Paid random items: display odds; respect `PolicyService` paid-random restrictions for underage accounts.
- Tune economy in `Config.luau` only; playtest after each live_ops bump.

---

## What we are not doing (unless kids ask)

Trading, PvP blob battles, off-platform reward links, mystery boxes for Robux without odds, gacha sold as “surprise food,” or collecting personal data for “leaderboard signup.”

---

_Skipped: did not re-read unmerged village/leaderboard PR diffs line-by-line; ideas assume those features land as described in playtests._