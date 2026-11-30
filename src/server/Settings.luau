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

-- One field per request, so a late echo of an older tap can't overwrite a newer field.
local function validate(...: any): boolean
	if select("#", ...) ~= 2 then
		return false
	end
	local field, value = ...
	if field == "MusicVolume" or field == "SfxVolume" then
		return SettingsMath.ValidVolume(value)
	end
	return field == "LowGraphics" and typeof(value) == "boolean"
end

local function onSet(player: Player, field: any, value: any)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	if field == "MusicVolume" then
		data.MusicVolume = value
	elseif field == "SfxVolume" then
		data.SfxVolume = value
	else
		data.LowGraphics = value
	end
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
