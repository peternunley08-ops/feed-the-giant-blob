--!strict
--[[
GloopMath: pure rules for the Great Gloop event (M18, issue #80). No instances and no clock
reads, so GloopMath.spec can check every rule from the Studio command bar. Numbers come from
Config.GreatGloop.

The clock: the Gloop wakes at the start of each Schedule slot (Config EverySeconds and
OffsetSeconds, UTC) and stays awake AwakeSeconds. WarningSeconds before a wake every player
sees the "wakes in 0:59" banner.

The goal: GoalSeconds of the combined throw rate, or SoloGoalSeconds for one player.
A player's rate is food mass divided by arm cooldown. The goal never drops below MinGoal.
]]

local Config = require(script.Parent.Config)
local Schedule = require(script.Parent.Schedule)

local settings = Config.GreatGloop

export type Phase = "Sleeping" | "Warning" | "Awake"
export type Clock = {
	phase: Phase,
	-- The scheduled wake that is running now, or else the next one.
	wakesAt: number,
	endsAt: number,
}
export type Prize = { Id: string, Name: string, Chance: number }

local GloopMath = {}

-- Where the schedule is at `now` (already shifted by any Studio offset).
function GloopMath.ClockAt(now: number): Clock
	local every, offset = settings.EverySeconds, settings.OffsetSeconds
	local current = Schedule.SlotStart(now, every, offset)
	if now < current + settings.AwakeSeconds then
		return { phase = "Awake", wakesAt = current, endsAt = current + settings.AwakeSeconds }
	end
	local nextWake = current + every
	local phase: Phase = if nextWake - now <= settings.WarningSeconds then "Warning" else "Sleeping"
	return { phase = phase, wakesAt = nextWake, endsAt = nextWake + settings.AwakeSeconds }
end

-- ":20" for a UTC time. Minutes are the same in every whole-hour time zone.
function GloopMath.MinuteLabel(utc: number): string
	return (":%02d"):format(math.floor(utc) % 3600 // 60)
end

-- One player's mass per second from their own food and arm.
function GloopMath.Rate(foodMass: number, cooldown: number): number
	if not (foodMass > 0 and foodMass < math.huge and cooldown > 0 and cooldown < math.huge) then
		return 0
	end
	return foodMass / cooldown
end

function GloopMath.Goal(rates: { number }): number
	local total = 0
	local players = 0
	for _, rate in rates do
		if rate > 0 and rate < math.huge then
			total += rate
			players += 1
		end
	end
	local seconds = if players == 1 then settings.SoloGoalSeconds else settings.GoalSeconds
	return math.max(settings.MinGoal, math.ceil(total * seconds))
end

-- Seconds of the helper's own income they earn. 0 = no reward.
-- popped: the Gloop was filled in time. hits / fill: this player's. goal: the final goal.
-- helpers: how many players reached MinHits (they share the goal for the fair-share math).
function GloopMath.RewardSeconds(
	popped: boolean,
	hits: number,
	fill: number,
	goal: number,
	helpers: number
): number
	if hits <= 0 then
		return 0
	end
	if not popped or hits < settings.MinHits then
		-- A nap, or a few throws on a POP: a thank-you that matches your share of the bar.
		-- Filling it would pay NapSeconds of income. A small share pays a small share.
		local share = if goal > 0 and fill > 0 then math.clamp(fill / goal, 0, 1) else 0
		return settings.NapSeconds * share
	end
	local fairShare = goal / math.max(1, helpers)
	local ratio = if fairShare > 0
		then math.clamp(fill / fairShare, 0, settings.MaxShareRatio)
		else 0
	return settings.PopFloorSeconds + settings.PopShareSeconds * ratio / settings.MaxShareRatio
end

-- Coins for `seconds` of income: coins per throw / arm cooldown x seconds, at least 1.
function GloopMath.IncomeCoins(coinsPerThrow: number, cooldown: number, seconds: number): number
	if seconds <= 0 then
		return 0
	end
	if not (cooldown > 0 and coinsPerThrow > 0) then
		return 1
	end
	return math.max(1, math.floor(coinsPerThrow / cooldown * seconds))
end

-- Did a POP helper qualify for tokens and a prize roll?
function GloopMath.EarnsTokens(popped: boolean, hits: number): boolean
	return popped and hits >= settings.MinHits
end

-- Picks a prize from a roll in [0, 100): the first Chance points are the first prize, the
-- next Chance points the second, and so on. nil = no prize this time.
function GloopMath.PrizeFor(roll: number): Prize?
	local edge = 0
	for _, prize in settings.Prizes do
		edge += prize.Chance
		if roll < edge then
			return prize
		end
	end
	return nil
end

-- Show every possible outcome of the free cosmetic roll.
function GloopMath.OddsText(): string
	local parts: { string } = {}
	local total = 0
	for _, prize in settings.Prizes do
		total += prize.Chance
		table.insert(parts, ("%g%% %s"):format(prize.Chance, prize.Name))
	end
	if total < 100 then
		table.insert(parts, ("%g%% nothing"):format(100 - total))
	end
	return table.concat(parts, " · ")
end

-- Percent of the goal, 0..100, rounded down so 99.9 never shows as 100.
function GloopMath.Percent(fill: number, goal: number): number
	if not (goal > 0) then
		return 0
	end
	return math.clamp(math.floor(fill / goal * 100), 0, 100)
end

return table.freeze(GloopMath)
