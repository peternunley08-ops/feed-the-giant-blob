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

return table.freeze(DailyMath)
