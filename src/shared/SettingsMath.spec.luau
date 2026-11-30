--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["SettingsMath.spec"])()
]]

local SettingsMath = require(script.Parent.SettingsMath)

return function()
	local passed = 0
	local function check(ok: boolean, label: string)
		if not ok then
			error("SettingsMath.spec: " .. label, 2)
		end
		passed += 1
	end

	check(SettingsMath.ValidVolume("Off"), "Off is valid")
	check(SettingsMath.ValidVolume("Low"), "Low is valid")
	check(SettingsMath.ValidVolume("Full"), "Full is valid")
	check(not SettingsMath.ValidVolume("Medium"), "Medium is invalid")
	check(not SettingsMath.ValidVolume(1), "number is invalid")
	check(SettingsMath.NextVolume("Off") == "Low", "Off cycles to Low")
	check(SettingsMath.NextVolume("Low") == "Full", "Low cycles to Full")
	check(SettingsMath.NextVolume("Full") == "Off", "Full cycles to Off")
	check(SettingsMath.Scale("Off") == 0, "Off scale is zero")
	check(SettingsMath.Scale("Full") > 0, "Full scale is audible")

	print(("SettingsMath.spec: %d passed"):format(passed))
end
