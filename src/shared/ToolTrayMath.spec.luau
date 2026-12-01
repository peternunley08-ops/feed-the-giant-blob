--!strict
--[[
Run from Studio command bar:

	require(game.ReplicatedStorage.Shared["ToolTrayMath.spec"])()
]]

local Config = require(script.Parent.Config)
local ToolTrayMath = require(script.Parent.ToolTrayMath)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function run()
	local cfg = Config.ToolTray
	assert(cfg.ButtonHeight >= 44, "ToolTray button height must be >= 44px for phones")

	eq(ToolTrayMath.FormatCaption("Snowball", ""), "Snowball", "name without tip")
	eq(ToolTrayMath.FormatCaption(" Hot cocoa ", " Warm sip "), "Hot cocoa\nWarm sip", "name + tip")
	eq(ToolTrayMath.FormatCaption("   ", "   "), "Tool", "blank fallback")

	eq(ToolTrayMath.TrayHeight(0, 46, 5), 0, "empty height")
	eq(ToolTrayMath.TrayHeight(1, 46, 5), 46, "one button")
	eq(ToolTrayMath.TrayHeight(3, 46, 5), 148, "three buttons")

	eq(ToolTrayMath.BottomOffset(1280, false, nil, cfg), cfg.BottomOffset, "desktop")
	eq(ToolTrayMath.BottomOffset(360, true, 120, cfg), cfg.NarrowTouchBottomOffset, "portrait")
	eq(ToolTrayMath.BottomOffset(844, true, 110, cfg), 122, "landscape clears jump")
	eq(ToolTrayMath.BottomOffset(1024, true, 170, cfg), 182, "tablet clears large jump")
	eq(ToolTrayMath.BottomOffset(844, true, nil, cfg), cfg.TouchBottomOffset, "touch fallback")

	local tools = { "Snowball", "Hot cocoa" }
	local action, target = ToolTrayMath.PickGamepadTarget(tools, "Snowball", "Hot cocoa")
	eq(action, "unequip", "held unequipped")
	eq(target, "Snowball", "held target")

	action, target = ToolTrayMath.PickGamepadTarget(tools, nil, "Snowball")
	eq(action, "equip", "re-equips last")
	eq(target, "Snowball", "last target")

	action, target = ToolTrayMath.PickGamepadTarget(tools, nil, "Removed")
	eq(action, "equip", "falls back to newest")
	eq(target, "Hot cocoa", "newest target")

	action, target = ToolTrayMath.PickGamepadTarget({}, nil, nil)
	eq(action, "none", "empty no-op")
	eq(target, nil, "empty target")

	-- Grid: 5 tools on landscape phones (844x390 and 667x375, bottom 122), a portrait phone
	-- (360x640, bottom 248) and desktop. Columns never pass the screen's right half.
	local rows, cols = ToolTrayMath.Grid(5, 844, 390, 122, 200, 128, 46, 5, 12)
	eq(rows, 2, "landscape rows")
	eq(cols, 3, "landscape cols")
	rows, cols = ToolTrayMath.Grid(5, 667, 375, 122, 200, 128, 46, 5, 12)
	eq(rows, 3, "small landscape rows")
	eq(cols, 2, "small landscape cols")
	rows, cols = ToolTrayMath.Grid(5, 360, 640, 248, 200, 128, 46, 5, 12)
	eq(rows, 5, "portrait rows")
	eq(cols, 1, "portrait cols")
	rows, cols = ToolTrayMath.Grid(2, 1920, 1080, 116, 200, 128, 46, 5, 12)
	eq(rows, 2, "desktop one column")
	eq(cols, 1, "desktop cols")
	rows, cols = ToolTrayMath.Grid(0, 1920, 1080, 116, 200, 128, 46, 5, 12)
	eq(rows + cols, 0, "empty grid")

	print("ToolTrayMath.spec: all passed")
end

return run
