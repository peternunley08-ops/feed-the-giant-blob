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
