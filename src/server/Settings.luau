--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SettingsMath = require(ReplicatedStorage.Shared.SettingsMath)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Settings = {}

local function sync(player: Player, data: PlayerData.Data)
	player:SetAttribute("MusicVolume", data.MusicVolume)
	player:SetAttribute("SfxVolume", data.SfxVolume)
	player:SetAttribute("LowGraphics", data.LowGraphics)
end

local function validate(...: any): boolean
	if select("#", ...) ~= 3 then
		return false
	end
	local music, sfx, lowGraphics = ...
	return SettingsMath.ValidVolume(music)
		and SettingsMath.ValidVolume(sfx)
		and typeof(lowGraphics) == "boolean"
end

local function onSet(player: Player, music: any, sfx: any, lowGraphics: any)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.MusicVolume = music
	data.SfxVolume = sfx
	data.LowGraphics = lowGraphics
	sync(player, data)
end

function Settings.Init()
	PlayerData.ProfileLoaded:Connect(function(player: Player)
		local data = PlayerData.Get(player)
		if data then
			if not SettingsMath.ValidVolume(data.MusicVolume) then
				data.MusicVolume = Config.Settings.DefaultMusicVolume
			end
			if not SettingsMath.ValidVolume(data.SfxVolume) then
				data.SfxVolume = Config.Settings.DefaultSfxVolume
			end
			if typeof(data.LowGraphics) ~= "boolean" then
				data.LowGraphics = Config.Settings.DefaultLowGraphics
			end
			sync(player, data)
		end
	end)

	RemoteGuard.On(RemoteNames.SetSettings, 4, validate, onSet)
end

return table.freeze(Settings)
