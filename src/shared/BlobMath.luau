--!strict

local Config = require(script.Parent.Config)

local BlobMath = {}

function BlobMath.Init() end

function BlobMath.PopMass(tier: number): number
	return Config.PopMassBase * Config.PopMassGrowth ^ (tier - 1)
end

function BlobMath.Scale(mass: number, tier: number): number
	local progress = math.clamp(mass / BlobMath.PopMass(tier), 0, 1)
	return 1 + progress * (Config.BlobMaxScale - 1)
end

function BlobMath.CoinMultiplier(tier: number): number
	return 1 + Config.TierCoinBonus * tier
end

function BlobMath.PopPayout(tier: number): number
	return math.floor(
		BlobMath.PopMass(tier) * Config.PopCoinsPerMass * BlobMath.CoinMultiplier(tier)
	)
end

function BlobMath.CoinPileAmount(tier: number, foodLevel: number, armLevel: number): number
	local coinsPerThrow = math.floor(Config.Foods[foodLevel].Coins * BlobMath.CoinMultiplier(tier))
	return math.floor(coinsPerThrow * Config.CoinPileIncomeSeconds / Config.ArmCooldowns[armLevel])
end

return table.freeze(BlobMath)
