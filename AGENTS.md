# AGENTS.md — rules every AI in this studio follows

(Copy this file into the root of every game repo. Codex and Cursor read it automatically. Claude Code: add a CLAUDE.md that says "Follow AGENTS.md".)

## The studio
We make fast, viral kids' games for Roblox (Luau) and Fortnite (UEFN/Verse).
Every game = one known genre + one twist + one instantly recognizable hook.

## How we work
1. **One task = one GitHub issue = one branch = one PR.** Branch name: `issue-<number>-<short-name>`.
2. **Stay in your lane.** Only touch the files the issue lists. If you need to change something else, say so in the PR instead of doing it.
3. **Small PRs.** If a PR is over ~300 lines, split it.
4. **Never merge your own PR.** Claude Code reviews, the owner playtests, then it merges.
5. **Explain in plain English** in the PR description: what changed, how to test it in Studio/UEFN.

## Lean code (Ponytail ruleset, MIT, (c) 2026 DietrichGebert, github.com/DietrichGebert/ponytail)
Write the smallest complete change. Before writing, read the code it touches and list every place it must reach (callers, config, specs). Then take the first option that fully works:
1. Does it need to exist? Skip features nobody asked for; name them in one line.
2. Already in this codebase (a module, helper, pattern)? Use it the way nearby code does.
3. A Roblox/UEFN built-in or device? Use it.
4. An installed dependency? Use it. Never add one for a few lines.
5. Otherwise the minimum code that works. No "for later" abstractions or options.
- Bug fix: grep every caller first, fix the root cause once in the shared code.
- New logic with a branch, loop, money or security leaves one small spec/self-check.
- A known shortcut gets a comment: `shortcut: <limit>, <when to upgrade>`.
- Never cut: server validation, rate limits, save-safety, content rules, accessibility, anything the task asked for.
- End every reply/PR with one line: what you skipped or did not check.

## Roblox (Luau) conventions
- Project uses **Rojo**. Code lives in `src/`:
  - `src/server/` → ServerScriptService
  - `src/client/` → StarterPlayerScripts
  - `src/shared/` → ReplicatedStorage
- Use `--!strict` at the top of new files.
- **Never trust the client.** Money, items, stats, and purchases are decided on the server only. Clients send requests through RemoteEvents; the server validates them.
- Rate-limit every RemoteEvent the client can fire.
- Saving: use **ProfileStore** (a proven open-source saving library, added to the game with its first save feature). Never call DataStoreService directly from game code.
- Put tunable numbers (prices, speeds, timers) in `src/shared/Config.luau`, not scattered in code.

## Fortnite (UEFN / Verse) conventions
- Prefer built-in **devices** over custom Verse when a device does the job.
- Verse files go in the project's Verse folder; one device per file.
- Always state in the PR which devices in the level the Verse code expects to be wired up.

## Content rules (non-negotiable — breaking these gets games deleted)
- No real people's names, faces, voices, or songs unless the repo has a `LICENSES.md` entry showing permission.
- No copied characters/art from other games, shows, or brands.
- Paid random rewards must display odds.
- No links or instructions sending players off-platform. Never ask players for personal info.
- Keep it all-ages: no gore, no gambling themes, no adult jokes.

## Codex (cloud tasks)
Codex reads this file automatically. These rules add to everything above.
- **Environment.** rojo, StyLua and selene are preinstalled. Do not run `rokit install`. api.github.com is unreachable from Codex cloud, so don't call `gh`; the owner opens the PR from the task.
- **Before the PR.** `stylua --check src` and `selene src` pass. New pure logic lives in a `src/shared/*Math.luau` module with a `*.spec.luau` next to it.
- **Config.** Add new tunables as one new `table.freeze` block appended at the end of `src/shared/Config.luau`, named after the task. Don't edit other blocks unless the task lists them; open PRs edit Config constantly and appending keeps merges clean.
- **Asset ids.** Animation, texture, sound and icon ids come from Config. `0` means "not uploaded yet" and the game must behave exactly as before with `0`. Only the owner uploads assets.
- **Cosmetic effects** respect Reduced Motion (`PopImpact.ReducedMotion()`) and get cheaper at low graphics quality.
- **Open PRs.** Before editing a file, check whether an open PR also edits it. If one does, say so in the PR and keep your diff small there.
- **PR description sections:** What changed / How to test in Studio (numbered clicks) / Specs / Vault note (up to 6 lines for the `game-studio` Systems note) / Skipped or not checked.
- **Never** publish the place, spend Robux, or add paid assets, plugins or API keys.
- Prompt pack: `game-studio/docs/plans/2026-12-14-codex-prompt-pack.md`.
