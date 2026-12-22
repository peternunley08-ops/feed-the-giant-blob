# Economy model and progression simulation (2026-12-02)

Tool: `src/shared/EconomySim.luau` (spec: `EconomySim.spec.luau`, run it in Studio to print the table).
Model: feed as fast as the arm allows, always buy the cheapest next upgrade (food or arm) once
affordable. Simplified: no boosts, mutations, plots, Mega POP, walking, world gates or daily rewards.

## Result with the current Config (one simulated hour)
| Tier | First POP at |
|---|---|
| 1 Green | 10 s |
| 2 Blue | 52 s |
| 3 Pink | 172 s (about 3 min) |
| 4 Gold | 443 s (about 7 min) |
| 5 Galaxy | 936 s (about 16 min) |
| 6 Rainbow | 1,945 s (about 32 min) |

After the hour: 7 POPs and about 1.25 million coins banked, unspent.

## What this says (read with the simplifications in mind)
- The first POP is fast, as designed (20 Apples at 0.5 s).
- All food and arm upgrades are bought within the first minutes, so after that coins pile up with
  almost nothing to spend them on in this model. In the real game the sinks are the world gates
  (900 / 4,500 / 20,000 / 75,000), plot and Wardrobe items; check that they absorb the late coins.
- Tier 6 repeats until rebirth, so an hour of play at the cap earns only 7 POPs: mass needed (400,000)
  is large relative to the late food mass (120). Late progress is feeding-speed bound, not coin bound.
- Nothing was changed. These are numbers for the owner to judge; no balance edit was made.

## Not modelled
Boosts (x3 coins, x5 POP shown in the HUD), mutation payout multipliers, Giant Feast event,
walking time between areas, Auto-Thrower, Blob Babies bonuses, rebirth. Add them before tuning.
