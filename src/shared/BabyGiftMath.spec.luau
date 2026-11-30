--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["BabyGiftMath.spec"])
]]

local BabyGiftMath = require(script.Parent.BabyGiftMath)
local Schedule = require(script.Parent.Schedule)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(
			("%s: expected %s, got %s"):format(
				tostring(label),
				tostring(expected),
				tostring(actual)
			),
			2
		)
	end
end

local NOON = Schedule.PacificToUtc(2026, 11, 30, 12, 0)
local TODAY = BabyGiftMath.PacificDay(NOON)

local function input(change: { [string]: any }): BabyGiftMath.Input
	local base: { [string]: any } = {
		GiverId = 1,
		FriendId = 2,
		AreFriends = true,
		Distance = 10,
		MaxDistance = 30,
		LastGiftDay = 0,
		Now = NOON,
	}
	for key, value in change do
		base[key] = value
	end
	return base :: any
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "the day flips at Pacific midnight, not UTC midnight",
		run = function()
			local lateEvening = Schedule.PacificToUtc(2026, 11, 30, 23, 59)
			local justAfter = Schedule.PacificToUtc(2026, 12, 1, 0, 1)
			eq(BabyGiftMath.PacificDay(lateEvening), TODAY, "23:59 is still today")
			eq(BabyGiftMath.PacificDay(justAfter), TODAY + 1, "00:01 is tomorrow")
			-- 23:59 Pacific is already the next day in UTC.
			eq(BabyGiftMath.CanGiftToday(TODAY, lateEvening), false, "still blocked at 23:59")
			eq(BabyGiftMath.CanGiftToday(TODAY, justAfter), true, "free again after midnight")
		end,
	},
	{
		name = "daylight saving does not shift the day boundary",
		run = function()
			local summer = Schedule.PacificToUtc(2026, 7, 4, 0, 30)
			local before = Schedule.PacificToUtc(2026, 7, 3, 23, 30)
			eq(BabyGiftMath.PacificDay(summer), BabyGiftMath.PacificDay(before) + 1, "summer")
		end,
	},
	{
		name = "a good gift passes",
		run = function()
			local ok, why = BabyGiftMath.Check(input({}))
			eq(ok, true, "ok")
			eq(why, nil, "no reason")
		end,
	},
	{
		name = "each refusal has its own reason",
		run = function()
			local _, toSelf = BabyGiftMath.Check(input({ FriendId = 1 }))
			eq(toSelf, "self", "self")
			local _, strangers = BabyGiftMath.Check(input({ AreFriends = false }))
			eq(strangers, "notFriends", "strangers")
			local _, far = BabyGiftMath.Check(input({ Distance = 31 }))
			eq(far, "tooFar", "far")
			local headless = input({})
			headless.Distance = nil
			local _, noCharacter = BabyGiftMath.Check(headless)
			eq(noCharacter, "tooFar", "no character (nil distance)")
			local _, nan = BabyGiftMath.Check(input({ Distance = 0 / 0 }))
			eq(nan, "tooFar", "NaN distance")
			local _, again = BabyGiftMath.Check(input({ LastGiftDay = TODAY }))
			eq(again, "alreadyToday", "already gifted today")
			local ok = BabyGiftMath.Check(input({ LastGiftDay = TODAY - 1 }))
			eq(ok, true, "yesterday's gift does not block")
		end,
	},
}

local passed = 0
for _, case in CASES do
	case.run()
	passed += 1
end

print(`BabyGiftMath.spec: {passed} passed`)

return passed
