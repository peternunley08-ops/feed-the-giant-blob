--!strict
-- Settings panel (issue #275): music and sound effects volume, Reduced Motion and the Goal Arrow
-- (#335), saved per player. The client sends all four; the server checks types, clamps volumes
-- to 0..1, saves to PlayerData and publishes them as player attributes of the same names.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SettingsMath = require(ReplicatedStorage.Shared.SettingsMath)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Settings = {}
local OLD_MUSIC_DEFAULT = 0.25

local function publish(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	-- Old or damaged saves fall back to the defaults.
	data.MusicVolume = SettingsMath.Volume(data.MusicVolume) or Config.Music.Volume
	-- Saves still on the old 0.25 default never moved the slider, so they get the new quieter one.
	if data.MusicVolume == OLD_MUSIC_DEFAULT then
		data.MusicVolume = Config.Music.Volume
	end
	data.SfxVolume = SettingsMath.Volume(data.SfxVolume) or Config.Settings.SfxDefault
	data.ReducedMotion = data.ReducedMotion == true
	data.WorldArrow = data.WorldArrow == true -- off unless turned on
	player:SetAttribute("MusicVolume", data.MusicVolume)
	player:SetAttribute("SfxVolume", data.SfxVolume)
	player:SetAttribute("ReducedMotion", data.ReducedMotion)
	player:SetAttribute("WorldArrow", data.WorldArrow)
end

function Settings.Init()
	RemoteGuard.On(
		RemoteNames.SaveSettings,
		Config.Settings.MaxPerSecond,
		function(music: any, sfx: any, reduced: any, arrow: any, ...: any)
			return select("#", ...) == 0 and SettingsMath.Clean(music, sfx, reduced, arrow) ~= nil
		end,
		function(player: Player, music: any, sfx: any, reduced: any, arrow: any)
			local data = PlayerData.Get(player)
			local musicVolume, sfxVolume, reducedMotion, goalArrow =
				SettingsMath.Clean(music, sfx, reduced, arrow)
			if data and musicVolume and sfxVolume and reducedMotion ~= nil and goalArrow ~= nil then
				data.MusicVolume = musicVolume
				data.SfxVolume = sfxVolume
				data.ReducedMotion = reducedMotion
				data.WorldArrow = goalArrow
				publish(player)
			end
		end
	)
	PlayerData.ProfileLoaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end
end

return table.freeze(Settings)
