# Home map areas (issue #337)

Owner request: fill the spawn map with 15+ small areas. Each one has a meaning, a look, and
something blobs or players DO there. This doc is the plan; the areas ship in PRs of ~3.

## Research (ideas only, nothing copied)

- **Hub maps on Roblox** (DevForum lobby/simulator threads): one clear center (our Great Gloop
  Plaza), small reward spots around it, "something to do while you wait", and ONE theme. A lobby
  with only paths and trees feels empty: what we have between the plot lanes today.
- **Town design** (Kevin Lynch's paths / edges / districts / nodes / landmarks, used by many
  open-world teams): every district gets its own look and purpose; tall landmarks help kids find
  their way; loud fun zones sit farther out, cozy ones near the center.
- **Cute pastel maps** (itch.io cute tag, mobile match-3 map write-ups): candy pastels, round
  tables, food as architecture, a playground next to a cafe. Start each spot from a story.

What we take: plaza = node; three rings of districts between the eight plot lanes; cozy spots
near the plaza, loud/big ones (arena, race track, maze, lookout tower) out at the edge; a tall
landmark per ring; every area is a little story about blobs doing something together.

## What is already on the map (do not overlap)

| Thing | Where |
|---|---|
| Plaza + Great Gloop, leaderboards, update sign | r <= 52 (center) |
| 8 paths + Sky Lap arches | along 0, 45, ... 315 deg, r 34-120, arches at r 78 |
| 8 plots (pad r 140, spawn r 188) | same 8 lanes; `isNearPlotLane` keeps 30 studs |
| Snowball piles | r 64 at 22.5 / 157.5 / 292.5 deg, + market and village |
| Squish Park | (-66, -27), r 72 at 202.5 deg |
| Blobmas Village + bell tower | (208, 86) r 45; tower (147, 74) |
| Frozen Lake (skating, wish dock) | (-214, -88), skip 50 |
| Winter Market | (88, -214), skip 72 |
| Walk-in shops + homes | r 205 at 67.5 / 112.5 / 157.5 / 247.5 / 337.5 deg |
| Sky Islands deck | (244, 140) |
| Hillside Lodge | (212, 224) (+X +Z corner) |
| Candy Cliffs | (-214, 214) (-X +Z corner) |
| Bubble Lagoon (#332) | (-214, -214); the other -Z corner (214, -214) stays free too, radius 80 |

Angles below are `atan2(Z, X)` in degrees, like `Config.Season.Scenes.Homes.GapAngles`.
Free gaps sit halfway between plot lanes (22.5 + 45k). Three rings fit there:

- **Inner ring** r 92-100 (100 where a snowball pile sits at r 64): R 16, next to the plaza.
- **Middle ring** r 140-160, between the plot pads and the shops: R 18-24.
- **Outer ring** r 250, past the shops near the map edge: R 20.

`HomeAreasLayout.spec` checks every area against all of the above plus each other.

## The areas

Each area: one ground-snapped floor, a picture sign (big icon + name), 1-3 blob characters, a
server ProximityPrompt (`VillageStalls.AddStall`: distance check, per-player cooldown, feedback
rate limit) and a small reward. Coins = 15 x tier (15-90). Yum = 20 s Yum boost. Cooldown 5 min
per area. Every area is a Blob Guide "Key Places" entry from `Config.HomeAreas.List`.
Part budget: <= 45 parts per area (the decor fill it replaces is ~6-10 props).
Motion (bobs, spins) is skipped with `PopImpact.ReducedMotion()`.

| # | Area | Story | Look (palette, signature props) | Players do | Reward | Spot | Parts |
|---|---|---|---|---|---|---|---|
| 1 | Blob Diner | Blobs cook for each other: the chef blob never eats alone. | cherry red + cream checkers; counter, two round tables with umbrellas, giant burger sign, chef blob | "Order a snack" at the counter | Yum | 67.5 deg, r 92 | 40 |
| 2 | Bounce Garden | Jelly mushrooms the blobs planted so they can bounce higher. | mint + lilac; 3 jelly mushroom pads, flower blobs, picket fence | "Smell the flowers" (mushrooms wobble) | Coins | 112.5 deg, r 92 | 38 |
| 3 | Blob Band Stage | The blob band plays every POP party. | night blue + gold; low stage, drum kit, two speaker stacks, 3 band blobs | "Play the drums" (band bops) | Coins | 337.5 deg, r 92 | 42 |
| 4 | Blob Nursery | Where new baby blobs nap before they find a home. | baby pink + sky blue; 3 cribs, star mobile, sleepy baby blobs, toy blocks | "Tuck in a baby" | Coins | 247.5 deg, r 92 | 36 |
| 5 | Team Picnic | Four blobs carry one giant cake: blobs share everything. | sunny yellow + grass green; picnic blankets, giant cake, 4 carrier blobs | "Share a snack" | Yum | 22.5 deg, r 100 | 34 |
| 6 | Goo Fountain | Make a wish and the fountain burps a bubble back. | aqua + white stone; 3-tier fountain, goo pool, coin sparkle | "Make a wish" | Coins | 157.5 deg, r 100 | 22 |
| 7 | Paint Splat Wall | Blobs paint the wall a new color every day. | rainbow on white; big wall of panels, paint buckets, painter blob | "Splat paint" (a panel changes color) | Coins | 292.5 deg, r 100 | 34 |
| 8 | Blob Arena | Friendly bump-off arena: no one loses, everyone wobbles. | red + gold ring; round bowl wall, bumper posts, bleachers, gong | "Bang the gong" | Coins | 202.5 deg, r 150 | 45 |
| 9 | Builders Yard | Blobs build a tower together, one block at a time. | orange + steel blue; crane, block stack, hard-hat blobs | "Help stack" (stack grows) | Coins | 157.5 deg, r 160 | 36 |
| 10 | Slime Lab | Blob scientists brew new flavours of goo. | lime + violet; bubbling vat, flasks, lab bench, goggles blob | "Mix a potion" | Yum | 112.5 deg, r 160 | 34 |
| 11 | Splash Pad | Blobs cool off after a big POP. | teal + coral; shallow pool, water jets, rubber ring | "Splash!" | Coins | 67.5 deg, r 160 | 28 |
| 12 | Star Lookout | A sleepy blob counts the stars every night. | indigo + silver; grassy mound, big telescope, star lamps | "Peek at the stars" | Coins | 337.5 deg, r 160 | 26 |
| 13 | Berry Garden | Blobs grow the giant berries they throw at the Gloop. | earthy brown + berry purple; raised beds, giant berries, gardener blob | "Pick a berry" | Yum | 247.5 deg, r 160 | 34 |
| 14 | Goo Golf | One-hole mini golf with a blob windmill. | putting green + white; green, flag, blob windmill, golf ball | "Putt!" | Coins | 292.5 deg, r 140 | 26 |
| 15 | Blob Race Track | Run the track: start flag to finish flag. | grey track + checkered; oval track, start + finish arches | timed run: "Start race" then "Finish!" inside the time window | Coins | 90 deg lane end, r 245 | 44 |
| 16 | Lookout Tower | Climb the steps to ring the lookout bell. | warm wood + red roof; tower, solid steps, bell | climb to the top, "Ring the bell" | Coins | 67.5 deg, r 250 | 45 |
| 17 | Story Circle | The oldest blob tells stories by the campfire. | ember orange + log brown; logs, campfire, storyteller blob | "Hear a story" | Yum | 157.5 deg, r 250 | 26 |
| 18 | Hedge Maze | A tiny maze with a prize blob in the middle. | hedge green + gold; solid hedge walls, prize pedestal | find the middle, "Grab the prize" | Coins | 337.5 deg, r 250 | 40 |

Spare spots for later (not in this issue): 112.5 / 247.5 deg outer ring (Blob Post Office,
Treehouse), lane ends at 0 / 180 / 270 deg (Sculpture Park, Pet Playground, Train Stop).
Spots may shift a few studs if the layout spec finds an overlap; the spec is the source of truth.

## Build order (PRs, ~3 areas each)

1. Doc, shared kit (`HomeAreasLayout` + spec, `AreaKit`, `HomeAreas` server, Blob Guide
   entries, decor exclusion), Diner, Bounce Garden, Band Stage.
2. Nursery, Team Picnic, Goo Fountain.
3. Paint Splat Wall, Arena, Builders Yard.
4. Slime Lab, Splash Pad, Star Lookout.
5. Berry Garden, Goo Golf, Race Track (+ race timing check and spec).
6. Lookout Tower, Story Circle, Hedge Maze.

## Rules

All-ages, original shapes only (no brands or characters), server decides every reward,
tunables in `Config.HomeAreas`, client builds are cosmetic, ReducedMotion respected.
