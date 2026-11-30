--!strict

local Config = require(script.Parent.Config)

export type VolumeLevel = "Off" | "Low" | "Full"

local ORDER: { VolumeLevel } = { "Off", "Low", "Full" }

local SettingsMath = {}

function SettingsMath.ValidVolume(value: any): boolean
	if typeof(value) ~= "string" then
		return false
	end
	for _, level in ORDER do
		if value == level then
			return true
		end
	end
	return false
end

function SettingsMath.NextVolume(current: string): VolumeLevel
	for index, level in ORDER do
		if current == level then
			return ORDER[index % #ORDER + 1]
		end
	end
	return Config.Settings.DefaultMusicVolume
end

function SettingsMath.Scale(level: string): number
	local scales = Config.Settings.VolumeScale :: { [string]: number }
	local scale = scales[level]
	return if typeof(scale) == "number" then scale else 1
end

return table.freeze(SettingsMath)
