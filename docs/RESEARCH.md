# Design research: Roblox collection and simulator games

Researched 2026-12-02 for Feed the Giant Blob. The goal is transferable principles only.
Do not copy names, art, UI, assets or exact numbers from any game below.
No player counts, revenue or rankings are claimed here. Anything marked **(unsourced)** is
design judgement or common knowledge that I could not tie to a public source in this pass.
Third-party guide sites (Sportskeeda, Pocket Gamer and similar) are secondary sources, and
their figures change between updates.

## Platform ground rules (Roblox Creator Docs)

- **Onboarding:** teach the essentials, get to the fun fast, and leave players wanting more.
  Long, prescriptive tutorials lose players just as confusion does. Named techniques:
  visual elements (in-world signs and trails), contextual tutorials, and timed hints that
  appear only for players who are stuck. End onboarding on a designed moment of joy.
  https://create.roblox.com/docs/production/game-design/onboarding ,
  https://create.roblox.com/docs/production/game-design/onboarding-techniques
- **Paid random items:** if a random outcome can be bought with Robux, or with currency bought
  with Robux, you must show the real numerical odds *before* the spend. Luck boosts and pity
  systems count too, and displayed odds must update while a boost is active. Check
  `PolicyService` `ArePaidRandomItemsRestricted` and hide or block these items where it is true.
  https://create.roblox.com/docs/production/monetization/paid-random-items
- **Accessibility:** respect the player's preferred text size, preferred transparency and
  `ReducedMotionEnabled` settings. Never signal an event with sound alone. Do not rely on color
  alone. https://create.roblox.com/docs/production/publishing/accessibility
- **Adaptive design:** every action must work with touch, keyboard and gamepad, and UI should
  scale with the player's settings.
  https://create.roblox.com/docs/production/publishing/adaptive-design

## Game-by-game
Each entry: (1) does well, (2) why it reads well, (3) avoid, (4) principle for us, then sources.
Items (2) and (4) are design analysis, not sourced claims.

### Pet Simulator 99 (BIG Games)
1. A dense loop: open eggs, equip a team, and the team farms for you. Many rarity tiers and a giant-variant chase keep it going.
2. Every action produces a visible creature or a number going up, and the followers on screen are a constant reward.
3. Premium eggs are sold for Robux, and the top variants have very low odds and rely on event eggs. This chase pressure does not suit kids.
4. The team you can see is the reward: equipped blobs pulse or grow when they help a feed. Rare blobs come from earned POPs, never from Robux-only eggs.
Sources: https://pocketgamer.com/roblox/pet-simulator-99-huge-pets/ , https://www.sportskeeda.com/roblox-news/pet-simulator-99-sad-egg-how-get-huge-pets

### Adopt Me! (Uplift Games)
1. Pets grow up through care tasks. Four grown pets of one kind combine into a glowing form, and four of those combine again. Pet pens age pets while the player is offline.
2. Nurturing is a theme every child understands, and progress shows on the creature itself, not in a menu.
3. Its trading enabled "trust trade" scams on young players, and the developer later had to add trade licenses, trade history and unfair-trade warnings. Reports cover children's large bills, and the age-up grind is long.
4. Show progress on the creature: blobs gain visible size or glow stages. Any fuse path uses duplicates the player owns. Skip trading, or keep it gift-only between friends.
Sources: https://en.wikipedia.org/wiki/Adopt_Me! , https://dotesports.com/roblox/news/all-roblox-adopt-me-pet-ages-and-levels , https://widgets.sportskeeda.com/roblox-news/adopt-me-pet-pen-guide

### Bee Swarm Simulator (Onett, solo developer)
1. Deep swarm composition: many creature types, rarity tiers and a capped hive. Players invented their own build meta. A yearly December event brings lapsed players back.
2. Each creature has a visible job in the field, and the hive physically displays your collection.
3. Recent seasonal quests were criticized as too grindy, and long gaps between updates tested loyal players.
4. Slot limits create choices: cap equipped followers and give blob types small, readable differences (feed speed, POP bonus, luck). NOTE: our "Blobmas" name sits very close to that game's well-known December event. Keep our name, quests and visuals clearly our own, and keep quests short.
Sources: https://rowatcher.com/news/bee-swarm-simulator-how-one-developer-built-a-roblox-empire-that-won-t-quit , https://devforum.roblox.com/t/--/282656/7

### Grow a Garden (Splitting Point)
1. A near-universal theme (plant and watch it grow). The garden keeps growing while the player is offline, and content ships weekly.
2. The developers credit simplicity and a theme anyone understands, and returning to a grown garden is its own reward.
3. Coverage says spending Robux helps a lot to get ahead (paraphrased from the Sportskeeda search summary, wording not verified). The sequel's plot stealing needs defensive pets, which is social friction for young players.
4. Reward the player for coming back: the giant blob "digests" while they are away, leaving a small, capped reward pile on the plot. Nothing on it can ever be taken.
Sources: https://gamesbeat.com/janzen-madsen-interview/ , https://www.sportskeeda.com/roblox-news/why-grow-garden-popular , https://rblxguide.com/games/grow-a-garden-2/updates/pets-that-stop-thieves (secondary)

### Blox Fruits (Gamer Robot)
1. A long, legible level ladder with zone gates: world regions unlock at fixed levels, and each found power changes how you play.
2. The next zone is always visible, and the level number tells you where you belong.
3. Random power rolls get more expensive as you level. The combat and PvP focus and the long grind do not suit a cozy kids' game.
4. A visible gate always shows the next goal: each hub area shows its requirement on the gate (for example "Feed 500 to open") with a progress bar.
Sources: https://blox-fruits.fandom.com/wiki/Levels , https://www.pocketgamer.com/roblox/blox-fruits-levelling-guide

### Theme Park Tycoon 2 (developer name not verified)
1. Free-form building on a personal plot that expands into adjacent plots, and parks become creative showcases.
2. Ownership is spatial ("this land is mine"), and you can see the expansion happen.
3. Free building has a steep learning curve for young players, and community guides exist mainly to teach building technique.
4. Decorate inside fixed slots: snap-to-slot decor plus Blobdex display pedestals give ownership pride without build complexity.
Sources: https://sportskeeda.com/roblox-news/theme-park-tycoon-2-a-beginner-s-guide , https://medium.com/alpha-official/envisions-tpt2-handbook-b2d4d96535fa

### Restaurant Tycoon 2 (Ultraw)
1. A readable management loop: more seats serve more customers, and a better rating brings more and richer visitors. You cook and serve by hand, then hire staff.
2. Doing the job by hand teaches the loop, so automation feels earned rather than a replacement for playing.
3. Guides warn new players off tempting early purchases, which means the shop does not signal value well (partly unsourced).
4. By hand first, then automate: the player hand-feeds the giant blob first. Upgrades unlock helper blobs that auto-feed, each one shown doing the work.
Sources: https://screenwiseapp.com/media/restaurant-tycoon-2-game , https://devforum.roblox.com/t/restaurant-tycoon-2-information/356970 , https://www.narcosis-the-game.com/?p=2002

## Cross-cutting topics

- **First session:** Use the Creator Docs funnel (essentials, then fun fast, then a joy moment).
  For us, the first feed happens within seconds, the first POP within the first few minutes, and
  the first blob lands in the Blobdex during that session (the timing targets are unsourced design
  targets). Use timed hints only for players who stall. Source: onboarding docs above.
- **HUD readability:** Show one primary currency and one "next goal" line. Use big tap targets
  and respect text-size settings (accessibility docs). Rule of thumb: no more than 3 or 4
  persistent HUD widgets **(unsourced)**.
- **Collection and formations:** Use a slot cap, plus distinct silhouettes per rarity (shape and
  size, not only color, per the accessibility docs). Keep a fixed rows-and-columns formation
  behind the player, as DevForum threads suggest, so it reads clearly and spreads out evenly.
  https://devforum.roblox.com/t/pet-follow-system-spacing-problems/3139818
- **Ownership and plots:** The plot is private, cannot be stolen from, and is decorated with
  slots. Visitors can admire it but not take from it (lessons from Adopt Me! and Grow a Garden above).
- **Progression clarity:** Gates show their requirements, each upgrade shows its before and
  after numbers, and the Blobdex shows "X of Y found" per area.
- **Monetization ethics:** Follow the paid-random-items policy: odds are shown before any spend
  and update while a boost is active. Prefer direct-purchase cosmetics (hats, trails, plot
  decor) over paid randomness. Add no countdown pressure in a kids' game, and nothing that sells
  power over other players **(ethics stance unsourced)**. Remember the publicized cases of
  children overspending (Adopt Me! article above).
- **Performance with many followers:** Build follower models on each client from a small piece of
  server state, such as an attribute listing equipped IDs. Move followers with AlignPosition or a
  single client loop, not per-pet raycasts. DevForum tests found loop structure mattered little.
  Capping the follower count is the common fix.
  https://devforum.roblox.com/t/how-to-make-a-very-optimized-pet-follower/3235258 ,
  https://devforum.roblox.com/t/optimize-pet-follow/3166935 .
  Hiding or simplifying followers that are far from the camera is a standard technique, but no
  DevForum thread I read mentioned it **(unsourced)**.
- **Accessibility:** Honor `ReducedMotionEnabled` for POP screen shake and confetti. Pair every
  POP sound with a visual burst. Mark rarity with shape and label, not color alone. Make every
  action reachable by touch, keyboard and gamepad (adaptive design docs).

## Recommendations for Feed the Giant Blob (ranked)

1. **Feeding: make the first feed and first POP fast.** A new player feeds within seconds
   with a single in-world arrow or trail, and the first POP is scripted to be reachable in the
   first few minutes and ends on a celebration. Use timed hints only for players who stall.
   (Roblox onboarding docs)
2. **Store: no paid randomness, and odds shown everywhere.** Sell cosmetics directly. If any
   random hatch or POP can ever be bought with Robux, show the real odds before the spend, update
   them while a boost is active, and respect `ArePaidRandomItemsRestricted`. (paid-random-items policy)
3. **Followers: client-built, capped and evenly spaced.** The server stores only equipped IDs. Each
   client builds the models and moves them with AlignPosition in a fixed grid. Cap the equipped
   count, and expand the cap through upgrades, not Robux. (DevForum threads above)
4. **POP: earned rarity with a readable reveal.** Rarer blobs come only from POPs the player
   earns. The reveal shows the rarity with shape, label and sound together, and the motion is
   reduced when `ReducedMotionEnabled` is on. (lessons from Pet Simulator 99, accessibility docs)
5. **Objectives: one "next goal" line that is always visible,** tied to visible gates such as
   "Feed 500 to light the next hub". Keep event quests short, which avoids the grind
   criticism of Bee Swarm's seasonal event. (Blox Fruits and Bee Swarm lessons)
6. **Blobdex: an "X of Y" collection per area with silhouettes for blobs not yet found,** plus
   plot pedestals that display favourites. Completing an area gives a cosmetic reward, not power
   **(unsourced: silhouette pattern)**. (Theme Park Tycoon 2 ownership lesson)
7. **Plots: private, cannot be stolen from, decorated with slots,** with a small capped
   "while you were away" reward when the player returns. Do not add trading, or limit it to gifts
   between friends. (Grow a Garden and Adopt Me! lessons)
8. **Upgrades: by hand first, then automate.** Early upgrades make hand-feeding stronger.
   Mid-game upgrades unlock helper blobs that feed the giant blob, each visibly doing the work.
   Every upgrade shows its before and after numbers. (Restaurant Tycoon 2 lesson)

## Could not verify
- Any player counts, revenue or rankings (deliberately excluded).
- Current Pet Simulator 99 egg odds and prices, and Blox Fruits' current level cap: sources conflict or are dated.
- Theme Park Tycoon 2 and Restaurant Tycoon 2 design intent: I found no developer interviews, only guides. I could not confirm Theme Park Tycoon 2's developer name.
- The Grow a Garden spending point is a paraphrase, not a quote.
- The PC Gamer Grow a Garden review could not be fetched, so its content is not used here.
- I found no developer source on how Adopt Me! designs its onboarding.
