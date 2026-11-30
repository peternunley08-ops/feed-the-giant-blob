--!strict

local VillageStallMath = {}

function VillageStallMath.cookieCoins(
	tier: number,
	coinsPerTier: number,
	minCoins: number,
	maxCoins: number
): number
	local wholeTier = if tier >= 1 then math.floor(tier) else 1
	return math.clamp(wholeTier * coinsPerTier, minCoins, maxCoins)
end

return table.freeze(VillageStallMath)
