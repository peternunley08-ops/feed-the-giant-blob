--!strict

local BlobMath = require(script.Parent.BlobMath)
local Config = require(script.Parent.Config)

local SECONDS_PER_DAY = 86400
local SECONDS_PER_WEEK = 7 * SECONDS_PER_DAY
-- Unix epoch (1970-01-01 00:00 UTC) was Thursday; Monday 1970-01-05 00:00 UTC is 4 days later.
local MONDAY_EPOCH_OFFSET = 4 * SECONDS_PER_DAY

local DailyMath = {}

-- Scales a daily coin reward with the player's tier payout, never below the base amount.
function DailyMath.ScaledReward(base: number, tier: number): number
	if typeof(base) ~= "number" or base ~= base or base <= 0 or base == math.huge then
		return 0
	end
	local safeBase = math.floor(base)
	local basePayout = Config.DailyScaleBasePayout
	if basePayout <= 0 then
		return safeBase
	end
	local safeTier = if typeof(tier) == "number" then tier else 1
	local scaled = math.floor(safeBase * BlobMath.PopPayout(safeTier) / basePayout)
	return math.max(safeBase, scaled)
end

-- Returns an integer week counter that increments every Monday at 00:00 UTC.
function DailyMath.UtcWeekIndex(now: number): number
	if typeof(now) ~= "number" or now ~= now or math.abs(now) == math.huge then
		return 0
	end
	return (now - MONDAY_EPOCH_OFFSET) // SECONDS_PER_WEEK
end

-- Normalizes DailyLoginCount on load; old saves with an existing streak keep those days.
function DailyMath.SanitizeLoginCount(rawCount: any, dailyStreak: any): number
	if
		typeof(rawCount) == "number"
		and rawCount == rawCount
		and rawCount > 0
		and rawCount < math.huge
	then
		return math.floor(rawCount)
	end
	if
		typeof(dailyStreak) == "number"
		and dailyStreak == dailyStreak
		and dailyStreak > 0
		and dailyStreak < math.huge
	then
		return math.floor(dailyStreak)
	end
	return 0
end

-- Returns clamped progress (0..goal), goal days, and remaining logins needed.
function DailyMath.GoalProgress(loginCount: number, goalDays: number?): (number, number, number)
	local goal = math.max(1, math.floor(goalDays or Config.DailyGoal.Days))
	local safe = if typeof(loginCount) == "number"
			and loginCount == loginCount
			and loginCount > 0
			and loginCount < math.huge
		then math.floor(loginCount)
		else 0
	local clamped = math.min(safe, goal)
	return clamped, goal, math.max(0, goal - clamped)
end

-- True only when the player has reached the goal and has not received the one-time reward yet.
function DailyMath.ShouldGrantGoal(
	loginCount: number,
	alreadyClaimed: boolean,
	goalDays: number?
): boolean
	if alreadyClaimed then
		return false
	end
	local clamped, goal = DailyMath.GoalProgress(loginCount, goalDays)
	return clamped >= goal
end

function DailyMath.GoalPromptText(
	loginCount: number,
	claimed: boolean,
	itemName: string,
	goalDays: number?
): string
	if claimed then
		return "Unlocked! " .. itemName .. " is in your Babies!"
	end
	local _, _, remaining = DailyMath.GoalProgress(loginCount, goalDays)
	if remaining <= 0 then
		return "Claim your daily reward to unlock " .. itemName .. "!"
	elseif remaining == 1 then
		return "1 more daily login and it's yours!"
	end
	return string.format("%d more daily logins and it's yours!", remaining)
end

return table.freeze(DailyMath)
