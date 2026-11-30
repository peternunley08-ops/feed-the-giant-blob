--!strict
--[[
Tests for MegaPopHourSchedule. Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["MegaPopHourSchedule.spec"])()
]]

local MegaPopHourSchedule = require(script.Parent.MegaPopHourSchedule)

local DAILY_7PM = { Hour = 19, Minute = 0 }
local WINDOW_MINUTES = 10

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "winter evening window",
		run = function()
			local opens, closes =
				MegaPopHourSchedule.Window(1796093999, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(opens, 1796094000, "opens 7:00 PM PST 30 Nov 2026")
			eq(closes, 1796094600, "closes 7:10 PM")
			eq(
				MegaPopHourSchedule.IsActive(1796094300, DAILY_7PM, WINDOW_MINUTES, 0),
				true,
				"mid-window"
			)
			eq(
				MegaPopHourSchedule.IsActive(1796093999, DAILY_7PM, WINDOW_MINUTES, 0),
				false,
				"one second before"
			)
		end,
	},
	{
		name = "summer evening window",
		run = function()
			local opens, closes =
				MegaPopHourSchedule.Window(1815271199, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(opens, 1815271200, "opens 7:00 PM PDT 10 Jul 2027")
			eq(closes, 1815271800, "closes 7:10 PM")
		end,
	},
	{
		name = "countdown and Studio shift",
		run = function()
			eq(
				MegaPopHourSchedule.SecondsUntilOpen(1796093999, DAILY_7PM, WINDOW_MINUTES, 0),
				1,
				"one second to open"
			)
			eq(
				MegaPopHourSchedule.IsActive(1796094300, DAILY_7PM, WINDOW_MINUTES, -900),
				true,
				"time shift into window"
			)
		end,
	},
}

return function()
	local passed = 0
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("MegaPopHourSchedule.spec: %s failed: %s"):format(case.name, tostring(err)), 0)
		end
		passed += 1
	end
	print(("MegaPopHourSchedule.spec: %d passed"):format(passed))
end
