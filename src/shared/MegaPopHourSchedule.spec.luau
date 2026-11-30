--!strict
--[[
Tests for MegaPopHourSchedule. Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["MegaPopHourSchedule.spec"])()
]]

local Config = require(script.Parent.Config)
local MegaPopHourSchedule = require(script.Parent.MegaPopHourSchedule)
local Schedule = require(script.Parent.Schedule)

local DAILY_7PM = { Hour = 19, Minute = 0 }
local WINDOW_MINUTES = 10
local LATE_NIGHT = { Hour = 23, Minute = 55 }

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "config offset is zero in repo",
		run = function()
			eq(Config.MegaPopHour.TimeOffsetSeconds, 0, "TimeOffsetSeconds")
		end,
	},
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
		name = "after close picks next day",
		run = function()
			local opens, closes =
				MegaPopHourSchedule.Window(1796094600, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(opens, 1796180400, "opens next 7:00 PM PST")
			eq(closes, 1796181000, "closes next 7:10 PM")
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
		name = "DST spring forward",
		run = function()
			local satOpens, satCloses =
				MegaPopHourSchedule.Window(1804993200, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(satOpens, 1804993200, "Sat Mar 13 2027 opens")
			eq(satCloses, 1804993800, "Sat Mar 13 2027 closes")
			local sunOpens, _sunCloses =
				MegaPopHourSchedule.Window(1805076000, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(sunOpens, 1805076000, "Sun Mar 14 2027 opens after spring forward")
		end,
	},
	{
		name = "DST fall back",
		run = function()
			local satOpens, _ = MegaPopHourSchedule.Window(1825552800, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(satOpens, 1825552800, "Sat Nov 6 2027 opens")
			local sunOpens, _ = MegaPopHourSchedule.Window(1825642800, DAILY_7PM, WINDOW_MINUTES, 0)
			eq(sunOpens, 1825642800, "Sun Nov 7 2027 opens after fall back")
		end,
	},
	{
		name = "late night window crosses midnight Pacific",
		run = function()
			local opensAt = Schedule.PacificToUtc(2027, 1, 15, 23, 55)
			local before = opensAt - 600
			local opens, closes = MegaPopHourSchedule.Window(before, LATE_NIGHT, WINDOW_MINUTES, 0)
			eq(opens, opensAt, "opens 23:55 Pacific")
			eq(closes, opens + WINDOW_MINUTES * 60, "closes after midnight Pacific")
			eq(
				MegaPopHourSchedule.IsActive(opens + 120, LATE_NIGHT, WINDOW_MINUTES, 0),
				true,
				"active after midnight"
			)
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
