--!strict
-- Studio command bar: require(game.StarterPlayer.StarterPlayerScripts.Client.Dopamine["CoinCounter.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local CoinCounter = require(script.Parent.CoinCounter)

return function()
	local settings = Config.Dopamine
	local heldShown, heldScale, heldDone =
		CoinCounter.Step(100, 260, -0.05, settings.CashRollSeconds, 1)
	assert(heldShown == 100 and heldScale == 1 and not heldDone, "Held payout stays put")

	local midShown, midScale, midDone =
		CoinCounter.Step(100, 260, settings.CashRollSeconds * 0.5, settings.CashRollSeconds, 1.2)
	assert(midShown == 180 and midScale >= 1.2 and not midDone, "Mid-roll retarget stays smooth")

	local endShown, endScale, endDone = CoinCounter.Step(
		123456789,
		123456999,
		settings.CashRollSeconds,
		settings.CashRollSeconds,
		1.1
	)
	assert(endShown == 123456999 and endScale == 1 and endDone, "Roll snaps cleanly to target")

	local zeroShown, zeroScale, zeroDone = CoinCounter.Step(50, 75, 0, 0, 1)
	assert(zeroShown == 75 and zeroScale == 1 and zeroDone, "Zero duration snaps at once")

	assert(settings.FlashInterval >= 1 / 3, "Camera flashes stay at or under 3 Hz")
end
