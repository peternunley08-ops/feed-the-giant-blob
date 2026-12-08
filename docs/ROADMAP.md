# Roadmap and requirements tracker (2026-12-02)

> **Snapshot note (2026-12-08):** written on the docs-map-current branch before main landed the 54-species
> BabySpecies system, Mythic rarity, outfits and pet formations (#373 to #381). Rows 14, 15, 18 to 22 describe
> modules (BlobRegistry, BlobRarity, FormationMath, BlobOutfitMath, and BlobdexView and BlobMasteryMath, which build on them) that were dropped in favour of main's
> versions and are not in the repo. Code still marked DONE or LOGIC ONLY lands through separate PRs.

Status words: DONE (built, linted, checked in Studio), LOGIC ONLY (pure tested module, not wired to
saves or UI), AUDITED (documented, nothing changed), NEEDS OWNER (blocked on an approval), TODO.

| # | Item | Status | Where / what is missing |
|---|---|---|---|
| 1 | Repo and gameplay audit | DONE | docs/AUDIT.md |
| 2 | UI baselines at 4 resolutions | TODO | only one 895x350 capture exists |
| 3 | Performance numbers | PARTIAL | docs/AUDIT.md; no MicroProfiler |
| 4 | Overhead map | DONE | docs/MAP_CURRENT.svg (diagram, not a screenshot) |
| 5 | Game research | DONE | docs/RESEARCH.md (guide-site facts may be stale) |
| 6 | PC HUD scale | DONE | UiStyle.HudScale; seen at 1080p only |
| 7 | HUD design tokens | TODO | |
| 8 | Currency format | DONE | NumberFormatter; coin pill uses it |
| 9 | Hold-to-feed | DONE | mouse verified in Play; gamepad R2 and touch not tested |
| 10 | Auto-feed explained | DONE | hint under the Auto-Thrower toggle |
| 11 | POP meter | DONE (unverified) | short captions, burst tick; states not hand-checked |
| 12 | Breathing outline bug | TODO | not fixed; bisect ruled out the glow Highlight and the sheen/shine/blush parts; cause still unknown (server Body is hidden only by LocalTransparencyModifier; one capture hinted it matters but was not conclusive) |
| 13 | Shared animation state | DONE | BlobAnimState used by BlobLife |
| 14 | 60-species registry | LOGIC ONLY | BlobRegistry; no models, placeholder lore |
| 15 | Rarity framework | LOGIC ONLY | BlobRarity; not shown in UI yet |
| 16 | Legacy migration and save schema | NEEDS OWNER | mapping of Eggs/Babies/Giant tiers to species |
| 17 | Terminology | DONE (display) | My Blobs / Blobdex / Blob Collection |
| 18 | Following + formations | PARTIAL | rows past five pets; no curved/compact kinds |
| 19 | Blobdex redesign | LOGIC ONLY | BlobdexView; UI not rebuilt |
| 20 | Customization | LOGIC ONLY | BlobOutfitMath; no UI or attachment points |
| 21 | Saved outfits | LOGIC ONLY | needs the save schema from 16 |
| 22 | Mastery | LOGIC ONLY | BlobMasteryMath; XP sources not defined |
| 23 | Five-area world | NEEDS OWNER | owner restored all 18 areas; consolidation needs a preview and a yes |
| 24 | Art direction | PARTIAL | fingerposts and shards only |
| 25 | Dynamic objectives | LOGIC ONLY | ObjectiveMath; not in the tracker UI |
| 26 | Onboarding pass | TODO | |
| 27 | Food variety | AUDITED | docs/SYSTEMS_AUDIT.md |
| 28 | Growth stages | AUDITED | docs/SYSTEMS_AUDIT.md |
| 29 | Bulk buy | LOGIC ONLY | BulkBuyMath; needs UI and a server remote |
| 30 | Economy simulator | DONE | EconomySim, docs/ECONOMY.md |
| 31 | Monetization | NEEDS OWNER | audit in docs/SYSTEMS_AUDIT.md; no product touched |
| 32 | Plot personalization | TODO | needs a saved field and TextService filtering on the server |
| 33 | Reduced motion | AUDITED | setting exists and is widely used |
| 34 | Sound | AUDITED | Music + SFX sliders exist; UI group has none |
| 35 | Camera and navigation | PARTIAL | fingerposts; no lantern trail |
| 36 | Social | TODO | no photo mode or plot visiting |
| 37 | Accessibility settings | AUDITED | gaps listed in SYSTEMS_AUDIT.md |
| 38 | Server authority | AUDITED | all 34 remote handlers use RemoteGuard |
| 39 | Performance regression tests | TODO | |
| 40 | Docs | DONE | this file, AUDIT, ECONOMY, SYSTEMS_AUDIT, RESEARCH; vault notes |

## Next, in order of value
1. Owner decides item 16 (what Eggs, Babies and Giant tiers become in the 60-species system). Everything
   marked LOGIC ONLY then connects to real saves and UI.
2. Fix item 12 (outline) with a part-by-part hide-and-capture bisect.
3. Wire BlobdexView and BlobRarity into a Blobdex screen, then BlobdexView discoveries into saves.
4. Wire ObjectiveMath into the tracker; add the lantern trail.

## Security notes
- No secrets in the repo; ProfileStore saves; remotes rate limited by RemoteGuard.
- New text input (plot or outfit names) must use TextService filtering on the server before it is shown.
- Nothing was published, no products were created or changed, no player data was deleted.
