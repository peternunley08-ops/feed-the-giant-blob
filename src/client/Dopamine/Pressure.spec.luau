--!strict
-- Studio command bar: require(game.StarterPlayer.StarterPlayerScripts.Client.Dopamine["Pressure.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Pressure = require(script.Parent.Pressure)

return function()
	local settings = Config.Dopamine
	assert(Pressure.Amount(0.84) == nil, "Pressure stays off below 85%")
	assert(Pressure.Amount(0.85) == (if settings.Enabled then 0 else nil), "Pressure starts at 85%")
	assert(Pressure.Amount(1) == (if settings.Enabled then 1 else nil), "Pressure peaks at 100%")
	assert(settings.PressureGlowHz.Max <= 3, "Glow stays at or under 3 Hz")
	assert(1 / (2 * settings.StripeSeconds) <= 3, "Pressure stripes stay at or under 3 Hz")
	assert(settings.FlashInterval >= 1 / 3, "Camera flashes stay at or under 3 Hz")
	assert(
		settings.CritChance > 0 and settings.CritChance <= 1,
		"Super Bite chance is a valid probability"
	)
	assert(settings.CritGrowth > 1, "Super Bite increases growth")
end
