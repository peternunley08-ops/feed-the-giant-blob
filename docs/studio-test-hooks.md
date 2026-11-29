# Studio test hooks

Start **Play** in Roblox Studio, switch to the **Server** view, and wait for the test
player's plot to load. In the server Command Bar, set one attribute at a time. In a
multiplayer test, select the intended player from Explorer under **Players**.

| Instance | Attribute | Value | Expected result |
| --- | --- | --- | --- |
| Test player | TestHatchEgg | true | Hatch a new egg immediately. The baby appears in the collection. The player needs a free pending-egg slot. |
| Test player | TestDropNow | true | Spawn a surprise drop on the player's plot if there is room. |
| ServerScriptService.Server | TestWeather | GoldenHour | Start the chosen weather for its normal duration. Use any name or ID from Config.WeatherTypes. |
| ServerScriptService.Server | TestFeast | true | Start the timed Giant Feast in the test server. |
| ServerScriptService.Server | TestWakeGloop | true | Wake the Great Gloop if it is sleeping. |

For example, run `game.ServerScriptService.Server:SetAttribute("TestWeather", "GoldenHour")`
or, in a solo test, `game.Players:GetPlayers()[1]:SetAttribute("TestDropNow", true)`.
Each attribute clears after it is read so the same command can run again.
