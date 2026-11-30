--!strict
--[[
Tests for NewYearMath. No test runner is installed, so run this from the Studio command bar:

	require(game.ReplicatedStorage.Shared["NewYearMath.spec"])()

It prints "NewYearMath.spec: N passed" or errors on the first failure. Nothing requires it in
game code. It expects Config.NewYear to be Jan 1 with a 2x gift. Expected UTC times are Pacific
standard time (UTC-8) on the 2027 New Year, worked out by hand (1 Jan 2027 00:00 UTC = 1798761600).
]]

local Config = require(script.Parent.Config)
local NewYearMath = require(script.Parent.NewYearMath)

local JAN1_UTC_MIDNIGHT = 1798761600
local HOUR = 3600

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "the Pacific/UTC boundary",
		run = function()
			-- Dec 31 23:30 PT is already Jan 1 in UTC (07:30), but not New Year in Pacific time.
			eq(NewYearMath.IsNewYearDay(JAN1_UTC_MIDNIGHT + 7.5 * HOUR), false, "Dec 31 23:30 PT")
			eq(
				NewYearMath.IsNewYearDay(JAN1_UTC_MIDNIGHT),
				false,
				"Jan 1 00:00 UTC = Dec 31 16:00 PT"
			)
			eq(NewYearMath.IsNewYearDay(JAN1_UTC_MIDNIGHT + 8 * HOUR), true, "Jan 1 00:00 PT")
			eq(NewYearMath.IsNewYearDay(JAN1_UTC_MIDNIGHT + 8.5 * HOUR), true, "Jan 1 00:30 PT")
			eq(
				NewYearMath.IsNewYearDay(JAN1_UTC_MIDNIGHT + 32 * HOUR - 1),
				true,
				"Jan 1 23:59:59 PT"
			)
			eq(NewYearMath.IsNewYearDay(JAN1_UTC_MIDNIGHT + 32 * HOUR), false, "Jan 2 00:00 PT")
		end,
	},
	{
		name = "gift multiplier",
		run = function()
			eq(
				NewYearMath.GiftMultiplier(JAN1_UTC_MIDNIGHT + 8.5 * HOUR),
				Config.NewYear.DailyGiftMultiplier,
				"Jan 1"
			)
			eq(NewYearMath.GiftMultiplier(JAN1_UTC_MIDNIGHT + 7.5 * HOUR), 1, "Dec 31")
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("NewYearMath.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("NewYearMath.spec: %d passed"):format(#CASES))
	return #CASES
end
