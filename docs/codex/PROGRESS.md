# Build progress

Run F1, D1 and A1 first, then the remaining steps in list order as their dependencies reach main.

| ID | Step | Status | Date | Needs | On main when |
| --- | --- | --- | --- | --- | --- |
| F1 | Stop Hold E popping the blob from the spawn pad edge | done | 2026-12-14 | none | src/shared/PopReachMath.luau exists |
| F2 | Harden saves and purchases | done | 2026-12-22 | #410 on main (src/shared/BabyPower.spec.luau exists) | src/shared/SaveMath.luau exists |
| A1 | Add the shared rig animation layer | todo |  | Config.Animations exists (PR #425) | src/client/RigAnimator.luau exists |
| A2 | Give the blob and babies spring physics | todo |  | A1 on main, #422 on main (src/shared/ThrowArc.luau exists), #413 on main (src/client/SnackPiles.client.luau mentions LeashPets) | src/shared/Spring.luau exists |
| A3 | Put the blob on its skinned jelly rig | todo |  | A1 and A2 on main, #423 on main (assets/Models/JellyBlob.fbx exists) | BlobLife.luau requires RigAnimator |
| A4 | Hatch and move the 54 babies with real clips | todo |  | A1 and A2 on main, #410 on main (src/shared/BabyPower.spec.luau exists), #413 on main | LeashPets.luau requires RigAnimator |
| A5 | Animate the player's throw and POP cheer | done | 2026-12-22 | A1 on main | src/client/ArmMoves.luau exists |
| B1 | Wire the VFX flipbooks into POP, drops and bites | todo |  | #422, #413 and #423 on main | src/client/VfxBurst.luau exists |
| B2 | Restyle the UI in Ink and Candy (colors, cards and buttons done 2026-12-22; close transition left) | todo |  | #422 on main, #418 on main (src/shared/NumberFormatter.luau exists), #419 on main | UiStyle.luau has a close transition in RegisterPanel |
| B3 | Light each map region with its own mood | todo |  | #412 on main | src/client/RegionLighting.luau exists |
| C1 | Run client frame work through one scheduler | todo |  | A3, A4, B1 and B3 done | src/client/FrameScheduler.luau exists |
| C2 | Turn on StreamingEnabled safely | todo |  | C1 on main | default.project.json has StreamingEnabled true |
| C3 | Sync sounds to animation markers and add volume sliders | todo |  | A3 and A4 on main, #420 on main (Config.Sounds has SnackBuy) | Config has an AnimSounds block |
| D1 | Add a GitHub Actions check | done | 2026-12-14 | none | .github/workflows/check.yml exists |
| D2 | Tune the economy with the simulator | todo |  | #417 on main (src/shared/EconomySim.luau exists) | docs/ECONOMY.md has a "First 60 minutes" table |
| D3 | Write the release playtest checklist | todo |  | every step above done | docs/launch/PLAYTEST.md exists |
