--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["ReferralThanksMath.spec"])()
]]

local Config = require(script.Parent.Config)
local ReferralThanksMath = require(script.Parent.ReferralThanksMath)
local SnackStandMath = require(script.Parent.SnackStandMath)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local DAY = 20785 * 86400

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "first pop once per referred player",
		run = function()
			eq(
				ReferralThanksMath.ShouldRewardFirstPop(0, 42, false),
				true,
				"first pop with referrer"
			)
			eq(ReferralThanksMath.ShouldRewardFirstPop(1, 42, false), false, "second pop")
			eq(ReferralThanksMath.ShouldRewardFirstPop(0, 42, true), false, "already rewarded")
			eq(ReferralThanksMath.ShouldRewardFirstPop(0, 0, false), false, "no referrer")
		end,
	},
	{
		name = "buddy burger at the milestone, once",
		run = function()
			local milestone = Config.Referrals.BuddyBurgerMilestone
			local function grants(joins: number, given: boolean): boolean
				return ReferralThanksMath.ShouldGrantBuddyBurger(joins, milestone, given)
			end
			eq(milestone, 3, "milestone is three")
			eq(grants(2, false), false, "two joins")
			eq(grants(3, false), true, "third join")
			eq(grants(5, false), true, "retry after a full bag")
			eq(grants(3, true), false, "never twice")
			local burger = SnackStandMath.GetSpecial("BuddyBurger")
			eq(burger, Config.Referrals.BuddyBurger, "snack is findable")
			eq(burger and burger.Chance, 0, "never in the stand's stock")
		end,
	},
	{
		name = "daily cap per inviter",
		run = function()
			local cap = 3
			local state = { Day = ReferralThanksMath.UtcDayIndex(DAY), Count = 0 }
			local ok, nextState = ReferralThanksMath.TryConsumeDailyGrant(state, cap, DAY)
			eq(ok, true, "first grant")
			eq(nextState.Count, 1, "count 1")
			ok, nextState = ReferralThanksMath.TryConsumeDailyGrant(nextState, cap, DAY + 3600)
			eq(ok, true, "second grant")
			ok, nextState = ReferralThanksMath.TryConsumeDailyGrant(nextState, cap, DAY + 7200)
			eq(ok, true, "third grant")
			ok, nextState = ReferralThanksMath.TryConsumeDailyGrant(nextState, cap, DAY + 10800)
			eq(ok, false, "fourth blocked")
			eq(nextState.Count, 3, "stays at cap")
			local okNext, freshState = ReferralThanksMath.TryConsumeDailyGrant(
				{ Day = state.Day, Count = cap },
				cap,
				DAY + 86400
			)
			eq(okNext, true, "resets next UTC day")
			eq(freshState.Count, 1, "new day count")
		end,
	},
}

return function(): number
	local passed = 0
	for _, case in CASES do
		case.run()
		passed += 1
	end
	print(`ReferralThanksMath.spec: {passed} passed`)
	return passed
end
