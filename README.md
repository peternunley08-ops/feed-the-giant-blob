# studio-kit

Starter template for every Roblox game in the studio. On GitHub, click **Use this template** to start a new game.

## First-time setup (once per PC)
1. Rokit (tool manager) is installed at `%USERPROFILE%\.rokit\bin`.
2. Install the Rojo plugin into Roblox Studio: `rojo plugin install`

## Working on a game
```powershell
rokit install          # installs rojo, stylua, selene at the pinned versions
rojo serve             # then click "Connect" in the Rojo plugin inside Studio
```
Edit files in `src/` (in Cursor or any editor). Changes sync into Studio live.

| Folder | Shows up in Studio as |
|---|---|
| `src/server` | ServerScriptService.Server |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client |
| `src/shared` | ReplicatedStorage.Shared |

## Before opening a PR
```powershell
stylua src             # format
selene src             # lint
```

Rules for people and AI tools: see [AGENTS.md](AGENTS.md).

## Automated game checks

Every pull request and push to main runs StyLua, Selene, a Rojo place build and the shared specs.
Open **Actions → Game checks → Summary** for the pass, fail and skip table. Failed specs include
details in the Shared specs log. Run the same checks from the repo root in PowerShell with Lune 0.11.2.

```powershell
stylua --check src scripts/run-pure-specs
selene src
rojo build -o "$env:TEMP/place.rbxl"
Get-Content -Raw scripts/run-pure-specs | lune run -
```

In Bash, use `lune run - < scripts/run-pure-specs`. The runner discovers `src/shared/*.spec.luau`
and provides Roblox datatypes, UTC timestamps and a deterministic generator for range tests.
Check exact Roblox random sequences in Studio. Run each SKIP there from the Command Bar,
for example `require(game.ReplicatedStorage.Shared["GloopSquad.spec"])()`.
Only add a spec to `studioOnly` with the engine dependency that requires Studio.
When bumping a tool in `rokit.toml`, update its Linux release checksum in the workflow too.
