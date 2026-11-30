--!strict
--[[
Tests for GloopMath (issue #80). No test runner is installed, so run this from the Studio
command bar:

	require(game.ReplicatedStorage.Shared["GloopMath.spec"])()

It prints "GloopMath.spec: N passed" or errors on the first failure. Nothing requires it in
game code. The expected values assume the Config.GreatGloop starting values.
]]

local Config = require(script.Parent.Config)
local GloopMath = require(script.Parent.GloopMath)

local settings = Config.GreatGloop

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-6 then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

-- 28 Nov 2026 00:00 UTC.
local MIDNIGHT = 20785 * 86400

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "the clock",
		run = function()
			local wake = MIDNIGHT + settings.OffsetSeconds
			local awake = GloopMath.ClockAt(wake)
			eq(awake.phase, "Awake", "awake at the slot start")
			eq(awake.endsAt, wake + settings.AwakeSeconds, "awake for AwakeSeconds")
			eq(GloopMath.ClockAt(wake + settings.AwakeSeconds).phase, "Sleeping", "asleep after")
			local warning = GloopMath.ClockAt(wake - settings.WarningSeconds)
			eq(warning.phase, "Warning", "warning starts WarningSeconds before")
			eq(warning.wakesAt, wake, "warning points at the coming wake")
			local early = GloopMath.ClockAt(wake - settings.WarningSeconds - 1)
			eq(early.phase, "Sleeping", "asleep before the warning")
			eq(early.wakesAt, wake, "the next wake is this slot")
			eq(GloopMath.MinuteLabel(wake), ":20", "minute label")
		end,
	},
	{
		name = "the goal scales with the players",
		run = function()
			near(GloopMath.Rate(4, 0.5), 8, "rate = mass / cooldown")
			eq(GloopMath.Rate(4, 0), 0, "a zero cooldown counts nothing")
			eq(GloopMath.Goal({}, true), settings.MinGoal, "an empty server uses MinGoal")
			eq(GloopMath.Goal({ 8 }, true), 8 * settings.SoloGoalSeconds, "one player")
			eq(
				GloopMath.Goal({ 8, 8, 4 }, false),
				20 * settings.GoalSeconds,
				"three players add up"
			)
			eq(
				GloopMath.Goal({ 8, 0 }, false),
				8 * settings.GoalSeconds,
				"a loading player still counts"
			)
			eq(
				GloopMath.Goal({ 8 }, false),
				8 * settings.GoalSeconds,
				"multiplayer with one valid rate"
			)
			eq(
				GloopMath.Goal({ 8, -1, 0 / 0, math.huge }, true),
				8 * settings.SoloGoalSeconds,
				"bad rates skip"
			)
			for arm, cooldown in Config.ArmCooldowns do
				for _, food in Config.Foods do
					local soloThrows = math.ceil(
						GloopMath.Goal({ GloopMath.Rate(food.Mass, cooldown) }, true) / food.Mass
					)
					eq(
						soloThrows <= settings.AwakeSeconds,
						true,
						"one throw per second can fill the goal, arm " .. arm
					)
				end
			end
		end,
	},
	{
		name = "rewards: floor, share and AFK",
		run = function()
			local goal = 900
			local top = settings.PopFloorSeconds + settings.PopShareSeconds
			local half = settings.PopFloorSeconds + settings.PopShareSeconds / 2
			eq(GloopMath.RewardSeconds(true, 0, 0, goal, 3), 0, "AFK gets nothing")
			eq(GloopMath.RewardSeconds(false, 0, 0, goal, 3), 0, "AFK gets nothing on a nap")
			near(
				GloopMath.RewardSeconds(false, 12, 300, goal, 3),
				settings.NapSeconds * (300 / goal),
				"a one-third nap pays one third"
			)
			near(
				GloopMath.RewardSeconds(false, 15, 45, goal, 1),
				settings.NapSeconds * 0.05,
				"a 5 percent nap pays 5 percent"
			)
			eq(GloopMath.RewardSeconds(false, 3, 0, goal, 1), 0, "hits with no fill pay nothing")
			eq(GloopMath.RewardSeconds(false, 3, 50, 0, 1), 0, "a zero goal pays nothing")
			eq(
				GloopMath.RewardSeconds(false, 3, goal * 2, goal, 1),
				settings.NapSeconds,
				"fill past the goal pays the full nap"
			)
			near(
				GloopMath.RewardSeconds(true, settings.MinHits - 1, 10, goal, 3),
				settings.NapSeconds * (10 / goal),
				"under MinHits scales with fill, not the POP reward"
			)
			local small = GloopMath.RewardSeconds(true, settings.MinHits, 1, goal, 3)
			eq(small >= settings.PopFloorSeconds and small < half, true, "a tiny helper: the floor")
			-- Fair share = 900 / 3 = 300, a ratio of 1 = halfway up the bonus.
			near(GloopMath.RewardSeconds(true, 40, 300, goal, 3), half, "a fair share")
			near(GloopMath.RewardSeconds(true, 90, 900, goal, 3), top, "the bonus is capped")
		end,
	},
	{
		name = "POP token and free roll eligibility",
		run = function()
			local goal = 900
			eq(GloopMath.EarnsTokens(true, 1), true, "one hit earns a token and a free roll")
			near(
				GloopMath.RewardSeconds(true, 1, 10, goal, 1),
				settings.NapSeconds * (10 / goal),
				"one hit earns share-based coins"
			)
			eq(
				GloopMath.EarnsTokens(true, settings.MinHits),
				true,
				"coin threshold also earns a token and roll"
			)
			local seconds = GloopMath.RewardSeconds(true, settings.MinHits, 10, goal, 1)
			eq(seconds >= settings.PopFloorSeconds, true, "coin threshold earns the larger payout")
			eq(GloopMath.EarnsTokens(true, 0), false, "no hits earns no token or roll")
			eq(GloopMath.RewardSeconds(true, 0, 0, goal, 1), 0, "no hits earns no coins")
			eq(GloopMath.EarnsTokens(false, 50), false, "a nap gives no token or roll")
		end,
	},
	{
		name = "income coins",
		run = function()
			eq(GloopMath.IncomeCoins(10, 0.5, 180), 3600, "20 coins/s for 180 s")
			eq(GloopMath.IncomeCoins(10, 0.5, 0), 0, "no seconds, no coins")
			eq(GloopMath.IncomeCoins(0, 0.5, 60), 1, "at least 1 coin")
		end,
	},
	{
		name = "prize odds",
		run = function()
			local first = settings.Prizes[1]
			local second = settings.Prizes[2]
			eq(GloopMath.PrizeFor(0), first, "roll 0 is the first prize")
			eq(GloopMath.PrizeFor(first.Chance - 0.01), first, "end of the first band")
			eq(GloopMath.PrizeFor(first.Chance), second, "start of the second band")
			eq(GloopMath.PrizeFor(first.Chance + second.Chance), nil, "past every band")
			eq(GloopMath.PrizeFor(99.99), nil, "top roll")
			local total = 0
			for _, prize in settings.Prizes do
				total += prize.Chance
			end
			eq(total <= 100, true, "chances fit in 100")
			eq(string.find(GloopMath.OddsText(), first.Name, 1, true) ~= nil, true, "odds text")
		end,
	},
	{
		name = "percent",
		run = function()
			eq(GloopMath.Percent(999, 1000), 99, "99.9 shows as 99")
			eq(GloopMath.Percent(2000, 1000), 100, "clamped to 100")
			eq(GloopMath.Percent(5, 0), 0, "no goal")
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("GloopMath.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("GloopMath.spec: %d passed"):format(#CASES))
	return #CASES
end
