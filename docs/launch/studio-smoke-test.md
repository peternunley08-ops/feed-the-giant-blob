# Studio smoke test — Feed the Giant Blob

Quick pass before you merge or publish. About 15–20 minutes. All steps are in Roblox Studio on your PC.

## 1. Open the place file

1. In File Explorer, open `builds/feed-the-giant-blob-MAIN.rbxl` from the **game-studio** repo. It is rebuilt from `main` after every merge, so it already contains `RunAllSpecs`. (If you are testing an unmerged branch, connect Rojo to that branch instead.)
2. **Good:** Studio loads the plaza with no missing-script errors in Output before you press Play.

## 2. Run every shared spec

1. Click the **Command Bar** (View → Command Bar if it is hidden).
2. Paste and run:

   `require(game.ReplicatedStorage.Shared.RunAllSpecs)()`

3. **Good:** Output lists `PASS` for each spec, ends with `N passed, 0 failed`, and the command returns `0`. The `0` shows as a result line under the Command Bar; scroll Output to see every line. Any `FAIL` line means stop: copy that Output line into a GitHub issue before playtesting.
4. `RunAllSpecs` does not run the 3 client specs or the server save spec. Run those by hand while the game is playing (step 3):
   - Client Command Bar (the default during Play Solo), one at a time:
     - `require(game.Players.LocalPlayer.PlayerScripts.Client["Tutorial.spec"])()`
     - `require(game.Players.LocalPlayer.PlayerScripts.Client.Dopamine["CoinCounter.spec"])()`
     - `require(game.Players.LocalPlayer.PlayerScripts.Client.Dopamine["Pressure.spec"])()`
   - Server Command Bar (click **Current: Client** on the Test tab to switch to **Server**):
     - `require(game.ServerScriptService.Server["AuditSaves.spec"])()`
   - **Good:** no red error in Output after each line.

## 3. Play Solo

1. Press **Play** (F5) — single player, not a server test.
2. Feed your blob, open a menu or two, walk the plaza for about one minute.
3. **Good:** No red errors in Output. Coin HUD, blob, and throws feel normal. Yellow warnings are OK only if you already know them.

## 4. Two players (friends + frenzy)

1. Stop play. Open the **Test** tab → **Clients and Servers** → start **2 players**.
2. On both clients, join as two different test users. Try inviting a friend flow if the UI is visible, and trigger anything frenzy-related (board timer, mega pop banner, etc.) if it is live in the session.
3. **Good:** Both players spawn on separate plots, no replication errors, friend/party UI does not break, frenzy visuals do not spam errors.

## 5. Phone width (HUD overlap)

1. Stop the server test. In the top bar, open the **Device** emulator and pick a phone preset, or set custom width to **360** px.
2. Press **Play** again and check corners of the screen (coins, buttons, event chips).
3. **Good:** Text and buttons stay on screen; nothing important is hidden under another UI layer.

## Done?

If every step looked **good**, the build is ready for a deeper playtest or publish checklist. If anything failed, note the Output line and fix on a branch before shipping.
