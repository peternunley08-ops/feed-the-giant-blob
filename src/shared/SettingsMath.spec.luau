--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["SettingsMath.spec"])()

local SettingsMath = require(script.Parent.SettingsMath)

return function()
	local music, sfx, reduced, arrow = SettingsMath.Clean(0.25, 1, true, false)
	assert(music == 0.25 and sfx == 1 and reduced == true and arrow == false, "keep valid values")
	music, sfx = SettingsMath.Clean(-3, 7, false, true)
	assert(music == 0 and sfx == 1, "clamp volumes to 0..1")
	music = SettingsMath.Clean(math.huge, 0.5, false, true)
	assert(music == 1, "clamp infinity")
	assert(SettingsMath.Clean(0 / 0, 0.5, false, true) == nil, "reject NaN")
	assert(SettingsMath.Clean("0.5", 0.5, false, true) == nil, "reject string volume")
	assert(SettingsMath.Clean(0.5, 0.5, 1, true) == nil, "reject non-boolean reduced motion")
	assert(SettingsMath.Clean(0.5, 0.5, true, nil) == nil, "reject missing arrow setting")
	assert(SettingsMath.Volume(nil) == nil, "missing attribute has no volume")
	print("SettingsMath.spec: 8 passed")
end
