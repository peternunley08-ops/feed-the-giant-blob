--!strict
--[[
Tests for WeeklyLimitedMath. No test runner is installed, so run this from the Studio command bar:

	require(game.ReplicatedStorage.Shared["WeeklyLimitedMath.spec"])()

It prints "WeeklyLimitedMath.spec: N passed" or errors on the first failure. Nothing requires it
in game code. Times are the Saturday 9 AM Pacific slots used in Schedule.spec.
]]

local Config = require(script.Parent.Config)
local WeeklyLimitedMath = require(script.Parent.WeeklyLimitedMath)

local SLOT = 1795885200 -- Saturday 9:00 AM PST
local DST_SLOT = 1793466000 -- Saturday 31 Oct 9:00 AM PDT, a week before the clocks go back

local function week(now: number): number
	return WeeklyLimitedMath.WeekId(now, { Weekday = 7, Hour = 9, Minute = 0 })
end

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "the week turns over exactly at Saturday 9 AM PT",
		run = function()
			eq(week(SLOT - 5 * 86400), week(SLOT - 1), "Monday, same week")
			eq(week(SLOT), week(SLOT - 1) + 1, "9:00 sharp, next week")
			eq(week(SLOT + 86400), week(SLOT - 1) + 1, "Sunday, next week")
		end,
	},
	{
		name = "week ids stay consecutive across the daylight saving change",
		run = function()
			eq(week(DST_SLOT), week(DST_SLOT - 1) + 1, "after the PDT slot")
			eq(week(DST_SLOT + 604800), week(DST_SLOT - 1) + 2, "after the PST slot")
		end,
	},
	{
		name = "the item rotates by week id",
		run = function()
			local rotation = { "A", "B", "C" }
			eq(WeeklyLimitedMath.ItemFor(0, rotation), "A", "week 0")
			eq(WeeklyLimitedMath.ItemFor(5, rotation), "C", "week 5")
			eq(WeeklyLimitedMath.ItemFor(6, rotation), "A", "wraps")
		end,
	},
	{
		name = "the saved count resets when the week id changes",
		run = function()
			eq(WeeklyLimitedMath.PopsThisWeek(100, 7, 100), 7, "same week keeps the count")
			eq(WeeklyLimitedMath.PopsThisWeek(100, 7, 101), 0, "next week starts at 0")
			eq(WeeklyLimitedMath.PopsThisWeek(0, 0, 101), 0, "new profile")
		end,
	},
	{
		name = "every Config rotation id is a Wardrobe item",
		run = function()
			for _, id in Config.WeeklyLimited.Rotation do
				local found = false
				for _, items in { Config.Wardrobe.Hats, Config.Wardrobe.Themes } do
					for _, item in items do
						found = found or item.Id == id
					end
				end
				eq(found, true, "Wardrobe item " .. id)
			end
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("WeeklyLimitedMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("WeeklyLimitedMath.spec: %d passed"):format(#CASES))
end
