--!strict
--[[
Tests for Schedule. No test runner is installed, so run this from the Studio command bar:

	require(game.ReplicatedStorage.Shared["Schedule.spec"])()

It prints "Schedule.spec: N passed" or errors on the first failure. Nothing requires it
in game code. Expected UTC values were checked against the America/Los_Angeles time zone
database (Node's Intl), not computed with the code under test.
]]

local Schedule = require(script.Parent.Schedule)

local SATURDAY_9AM: Schedule.Weekly = { Weekday = 7, Hour = 9, Minute = 0 }
local SATURDAY_830AM: Schedule.Weekly = { Weekday = 7, Hour = 8, Minute = 30 }
local FEAST_MINUTES = 30

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "calendar conversions",
		run = function()
			eq(Schedule.DaysFromCivil(1970, 1, 1), 0, "epoch")
			eq(Schedule.DaysFromCivil(2026, 11, 28), 20785, "28 Nov 2026")
			eq(Schedule.DaysFromCivil(2000, 3, 1), 11017, "1 Mar 2000")
			local y, m, d = Schedule.CivilFromDays(Schedule.DaysFromCivil(2024, 2, 29))
			eq(y * 10000 + m * 100 + d, 20240229, "leap day round trip")
			eq(Schedule.WeekdayOfDays(0), 5, "1 Jan 1970 is a Thursday")
			eq(Schedule.WeekdayOfDays(20785), 7, "28 Nov 2026 is a Saturday")
		end,
	},
	{
		name = "Pacific offsets and DST switches",
		run = function()
			-- 2026 DST ends 1 Nov at 09:00 UTC; 2027 DST starts 14 Mar at 10:00 UTC.
			eq(Schedule.PacificOffsetSeconds(1793523600 - 1), -7 * 3600, "last PDT second")
			eq(Schedule.PacificOffsetSeconds(1793523600), -8 * 3600, "first PST second")
			eq(Schedule.PacificOffsetSeconds(1805018400 - 1), -8 * 3600, "last PST second")
			eq(Schedule.PacificOffsetSeconds(1805018400), -7 * 3600, "first PDT second")
			eq(Schedule.PacificToUtc(2026, 11, 28, 9, 0), 1795885200, "winter 9 AM = 17:00 UTC")
			eq(Schedule.PacificToUtc(2027, 7, 10, 9, 0), 1815235200, "summer 9 AM = 16:00 UTC")
		end,
	},
	{
		name = "next weekly update",
		run = function()
			eq(Schedule.NextWeekly(1795884000, SATURDAY_9AM), 1795885200, "Sat 8:40 -> today 9:00")
			eq(Schedule.NextWeekly(1795885200, SATURDAY_9AM), 1796490000, "at 9:00 -> next week")
			eq(Schedule.NextWeekly(1796252400, SATURDAY_9AM), 1796490000, "Wed -> Sat 5 Dec")
			eq(Schedule.NextWeekly(1793386800, SATURDAY_9AM), 1793462400, "Fri 30 Oct (PDT)")
			-- Sat 6 Mar 2027 noon PST -> Sat 13 Mar 9:00, still PST (DST starts 14 Mar).
			eq(Schedule.NextWeekly(1804363200, SATURDAY_9AM), 1804957200, "before DST start")
			-- Sat 31 Oct 2026 10:00 PDT -> Sat 7 Nov 9:00 PST, across the DST end.
			eq(Schedule.NextWeekly(1793466000, SATURDAY_9AM), 1794070800, "across DST end")
		end,
	},
	{
		name = "next update from the release day",
		run = function()
			local nov28 = { Year = 2026, Month = 11, Day = 28 }
			local dec12 = { Year = 2026, Month = 12, Day = 12 }
			eq(Schedule.NextUpdateAt(nov28, SATURDAY_9AM), 1796490000, "28 Nov build -> 5 Dec")
			eq(Schedule.NextUpdateAt(dec12, SATURDAY_9AM), 1797699600, "12 Dec build -> 19 Dec")
		end,
	},
	{
		name = "Feast window",
		run = function()
			-- Sat 7 Nov 2026: the window is 08:30-09:00 PST = 16:30-17:00 UTC.
			local opens, closes = Schedule.FeastWindow(1794068940, SATURDAY_830AM, FEAST_MINUTES)
			eq(opens, 1794069000, "opens 8:30")
			eq(closes, 1794070800, "closes 9:00")
			eq(Schedule.IsFeastTime(1794068999, SATURDAY_830AM, FEAST_MINUTES), false, "8:29:59")
			eq(Schedule.IsFeastTime(1794069000, SATURDAY_830AM, FEAST_MINUTES), true, "8:30:00")
			eq(Schedule.IsFeastTime(1794070799, SATURDAY_830AM, FEAST_MINUTES), true, "8:59:59")
			eq(Schedule.IsFeastTime(1794070800, SATURDAY_830AM, FEAST_MINUTES), false, "9:00:00")
			local midOpens = Schedule.FeastWindow(1794070000, SATURDAY_830AM, FEAST_MINUTES)
			eq(midOpens, 1794069000, "mid-window keeps the current window")
			local nextOpens = Schedule.FeastWindow(1794070800, SATURDAY_830AM, FEAST_MINUTES)
			eq(nextOpens, 1794069000 + 7 * 86400, "after the window -> next week")
		end,
	},
	{
		name = "countdown text",
		run = function()
			eq(Schedule.FormatCountdown(2 * 86400 + 4 * 3600 + 12 * 60 + 5), "2d 4h 12m 5s", "days")
			eq(Schedule.FormatCountdown(3600), "1h 0m 0s", "one hour")
			eq(Schedule.FormatCountdown(61), "1m 1s", "minutes")
			eq(Schedule.FormatCountdown(0.2), "1s", "a fraction rounds up")
			eq(Schedule.FormatCountdown(0), nil, "zero")
			eq(Schedule.FormatCountdown(-30), nil, "never negative")
			eq(Schedule.FormatCountdown(0 / 0), nil, "NaN")
			eq(Schedule.FormatCountdown(math.huge), nil, "infinity")
		end,
	},
	{
		name = "version compare",
		run = function()
			eq(Schedule.CompareVersions("1.1.0", "1.0.9"), 1, "minor beats patch")
			eq(Schedule.CompareVersions("1.0.10", "1.0.9"), 1, "numeric, not text")
			eq(Schedule.CompareVersions("1.0", "1.0.0"), 0, "missing part is 0")
			eq(Schedule.CompareVersions("", "0.1.0"), -1, "never seen is oldest")
			eq(Schedule.CompareVersions("0.9.0", "1.0.0"), -1, "older")
		end,
	},
	{
		name = "repeating slots (the Great Gloop at :20 every hour)",
		run = function()
			-- 28 Nov 2026 00:00 UTC.
			local midnight = 20785 * 86400
			eq(Schedule.SlotStart(midnight + 1200, 3600, 1200), midnight + 1200, "exactly :20")
			eq(Schedule.SlotStart(midnight + 1199, 3600, 1200), midnight - 2400, "just before :20")
			eq(Schedule.NextSlot(midnight + 1200, 3600, 1200), midnight + 4800, "next after :20")
			eq(Schedule.NextSlot(midnight + 5, 3600, 1200), midnight + 1200, "next from :00")
			eq(Schedule.SlotStart(midnight + 2500, 1200, 0), midnight + 2400, "every 20 min")
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("Schedule.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("Schedule.spec: %d passed"):format(#CASES))
	return #CASES
end
