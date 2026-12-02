--!strict
-- Settings panel (issue #275): music and sound effects volume and Reduced Motion, saved per
-- player. The client sends all three; the server checks types, clamps volumes to 0..1, saves to
-- PlayerData and publishes them as player attributes MusicVolume, SfxVolume and ReducedMotion.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SettingsMath = require(ReplicatedStorage.Shared.SettingsMath)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Settings = {}

local function publish(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	-- Old or damaged saves fall back to the defaults.
	data.MusicVolume = SettingsMath.Volume(data.MusicVolume) or Config.Music.Volume
	data.SfxVolume = SettingsMath.Volume(data.SfxVolume) or Config.Settings.SfxDefault
	data.ReducedMotion = data.ReducedMotion == true
	player:SetAttribute("MusicVolume", data.MusicVolume)
	player:SetAttribute("SfxVolume", data.SfxVolume)
	player:SetAttribute("ReducedMotion", data.ReducedMotion)
end

function Settings.Init()
	RemoteGuard.On(
		RemoteNames.SaveSettings,
		Config.Settings.MaxPerSecond,
		function(music: any, sfx: any, reduced: any, ...: any)
			return select("#", ...) == 0 and SettingsMath.Clean(music, sfx, reduced) ~= nil
		end,
		function(player: Player, music: any, sfx: any, reduced: any)
			local data = PlayerData.Get(player)
			local musicVolume, sfxVolume, reducedMotion = SettingsMath.Clean(music, sfx, reduced)
			if data and musicVolume and sfxVolume and reducedMotion ~= nil then
				data.MusicVolume = musicVolume
				data.SfxVolume = sfxVolume
				data.ReducedMotion = reducedMotion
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
