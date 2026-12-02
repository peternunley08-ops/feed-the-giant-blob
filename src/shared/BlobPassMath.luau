--!strict
-- Pure season-pass math, validation and save sanitization for Blob Pass (issue #302).

local Config = require(script.Parent.Config)
local Schedule = require(script.Parent.Schedule)

export type Track = "Free" | "Premium"
export type Reward = {
	Kind: string,
	Label: string,
	Amount: number?,
	Id: string?,
	FallbackCoins: number?,
}
export type PassState = {
	SeasonId: string,
	Xp: number,
	FreeMask: number,
	PremiumMask: number,
}

local PASS = Config.BlobPass
local TIERS = PASS.Tiers
local TIER_COUNT = #TIERS
local FULL_MASK = bit32.lshift(1, TIER_COUNT) - 1
local MAX_XP = TIER_COUNT * PASS.XpPerTier

local BlobPassMath = {}

function BlobPassMath.TierCount(): number
	return TIER_COUNT
end

function BlobPassMath.MaxXp(): number
	return MAX_XP
end

function BlobPassMath.EndsAtUtc(): number
	local e = PASS.EndsOn
	return Schedule.PacificToUtc(e.Year, e.Month, e.Day, e.Hour, e.Minute)
end

function BlobPassMath.IsActive(nowUtc: number): boolean
	return typeof(nowUtc) == "number" and nowUtc == nowUtc and nowUtc < BlobPassMath.EndsAtUtc()
end

function BlobPassMath.EndsText(nowUtc: number): string
	local rem = BlobPassMath.EndsAtUtc() - nowUtc
	local formatted = Schedule.FormatCountdown(rem)
	return if formatted then `Ends in {formatted}` else "Season ended"
end

function BlobPassMath.SanitizeXp(xp: any): number
	if typeof(xp) ~= "number" or xp ~= xp or xp <= 0 then
		return 0
	end
	if xp >= MAX_XP then
		return MAX_XP
	end
	return math.floor(xp)
end

function BlobPassMath.SanitizeMask(mask: any): number
	if typeof(mask) ~= "number" or mask ~= mask or mask < 0 or mask == math.huge then
		return 0
	end
	return bit32.band(math.floor(mask), FULL_MASK)
end

-- Ensures old profiles (nil) and new seasons always load clean defaults.
function BlobPassMath.Sanitize(raw: any, seasonId: string?): PassState
	local targetSeason = seasonId or PASS.SeasonId
	if typeof(raw) ~= "table" or raw.SeasonId ~= targetSeason then
		return { SeasonId = targetSeason, Xp = 0, FreeMask = 0, PremiumMask = 0 }
	end
	return {
		SeasonId = targetSeason,
		Xp = BlobPassMath.SanitizeXp(raw.Xp),
		FreeMask = BlobPassMath.SanitizeMask(raw.FreeMask),
		PremiumMask = BlobPassMath.SanitizeMask(raw.PremiumMask),
	}
end

function BlobPassMath.TierForXp(xp: number): number
	return math.clamp(math.floor(BlobPassMath.SanitizeXp(xp) / PASS.XpPerTier), 0, TIER_COUNT)
end

function BlobPassMath.TierProgress(xp: number): (number, number, number)
	local safe = BlobPassMath.SanitizeXp(xp)
	local tier = BlobPassMath.TierForXp(safe)
	if tier >= TIER_COUNT then
		return TIER_COUNT, PASS.XpPerTier, PASS.XpPerTier
	end
	return tier, safe - tier * PASS.XpPerTier, PASS.XpPerTier
end

function BlobPassMath.IsClaimed(mask: number, tier: number): boolean
	if typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > TIER_COUNT then
		return false
	end
	return bit32.band(BlobPassMath.SanitizeMask(mask), bit32.lshift(1, tier - 1)) ~= 0
end

function BlobPassMath.MarkClaimed(mask: number, tier: number): number
	if typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > TIER_COUNT then
		return BlobPassMath.SanitizeMask(mask)
	end
	return bit32.bor(BlobPassMath.SanitizeMask(mask), bit32.lshift(1, tier - 1))
end

function BlobPassMath.RewardFor(tier: number, track: any): Reward?
	local entry = if typeof(tier) == "number" and tier % 1 == 0 then TIERS[tier] else nil
	if not entry then
		return nil
	end
	if track == "Free" then
		return entry.Free :: any
	elseif track == "Premium" then
		return entry.Premium :: any
	end
	return nil
end

function BlobPassMath.CanClaim(
	state: PassState,
	tier: any,
	track: any,
	ownsPremium: boolean
): (boolean, string)
	if typeof(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > TIER_COUNT then
		return false, "tier"
	end
	if track ~= "Free" and track ~= "Premium" then
		return false, "track"
	end
	if BlobPassMath.TierForXp(state.Xp) < tier then
		return false, "locked"
	end
	if track == "Premium" and not ownsPremium then
		return false, "premium"
	end
	local mask = if track == "Free" then state.FreeMask else state.PremiumMask
	if BlobPassMath.IsClaimed(mask, tier) then
		return false, "claimed"
	end
	return true, "ok"
end

function BlobPassMath.UnclaimedCount(
	xp: number,
	freeMask: number,
	premiumMask: number,
	ownsPremium: boolean
): number
	local unlocked = BlobPassMath.TierForXp(xp)
	local count = 0
	for tier = 1, unlocked do
		if not BlobPassMath.IsClaimed(freeMask, tier) then
			count += 1
		end
		if ownsPremium and not BlobPassMath.IsClaimed(premiumMask, tier) then
			count += 1
		end
	end
	return count
end

return table.freeze(BlobPassMath)
