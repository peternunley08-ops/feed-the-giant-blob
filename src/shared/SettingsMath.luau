--!strict
-- Checks Settings panel values (issue #275). Shared so the server validates and the client
-- reads attributes with the same rules.

local SettingsMath = {}

-- A volume clamped to 0..1, or nil for anything that is not a real number (NaN included).
function SettingsMath.Volume(value: any): number?
	if typeof(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(value, 0, 1)
end

-- The five values a client sends, cleaned; nil if any has the wrong type.
function SettingsMath.Clean(
	music: any,
	sfx: any,
	reduced: any,
	arrow: any,
	leashOff: any
): (number?, number?, boolean?, boolean?, boolean?)
	local musicVolume = SettingsMath.Volume(music)
	local sfxVolume = SettingsMath.Volume(sfx)
	if
		not musicVolume
		or not sfxVolume
		or typeof(reduced) ~= "boolean"
		or typeof(arrow) ~= "boolean"
		or typeof(leashOff) ~= "boolean"
	then
		return nil, nil, nil, nil, nil
	end
	return musicVolume, sfxVolume, reduced, arrow, leashOff
end

return table.freeze(SettingsMath)
