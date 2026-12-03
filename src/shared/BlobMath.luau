--!strict

local Config = require(script.Parent.Config)
local MutationMath = require(script.Parent.MutationMath)

local tierCount = #Config.BlobTiers
assert(
	#Config.PopMassByTier == tierCount
		and #Config.MaxScaleByTier == tierCount
		and #Config.PopPayoutByTier == tierCount,
	"PopMassByTier, MaxScaleByTier and PopPayoutByTier need one entry per BlobTiers entry"
)

local BlobMath = {}

function BlobMath.Init() end

-- Turns any saved or replicated tier into a valid ladder index (1..tierCount).
-- The last tier repeats, so a tier past the end reads the last entry.
function BlobMath.LadderTier(tier: number): number
	if tier ~= tier then
		return 1
	end
	return math.clamp(math.floor(tier), 1, tierCount)
end

function BlobMath.PopMass(tier: number, bigBangs: number?): number
	local base = Config.PopMassByTier[BlobMath.LadderTier(tier)]
	if not bigBangs or bigBangs <= 0 then
		return base
	end
	return math.floor(base * Config.BigBangMassGrowth ^ math.floor(bigBangs) + 0.5)
end

function BlobMath.BigBangCoinMultiplier(bigBangs: number): number
	return 1 + math.max(0, math.floor(bigBangs)) * Config.BigBangCoinBonus
end

function BlobMath.ShapeForBigBang(bigBangs: number): string
	return Config.BigBangShapes[math.clamp(math.floor(bigBangs) + 1, 1, #Config.BigBangShapes)]
end

function BlobMath.MaxScale(tier: number): number
	return Config.MaxScaleByTier[BlobMath.LadderTier(tier)]
end

function BlobMath.Scale(mass: number, tier: number, bigBangs: number?): number
	local progress = math.clamp(mass / BlobMath.PopMass(tier, bigBangs), 0, 1)
	return 1 + progress * (BlobMath.MaxScale(tier) - 1)
end

function BlobMath.CoinMultiplier(tier: number): number
	return 1 + Config.TierCoinBonus * tier
end

function BlobMath.PopPayout(tier: number, mutationId: string?): number
	local base = Config.PopPayoutByTier[BlobMath.LadderTier(tier)]
	return math.floor(base * MutationMath.PayoutMultiplier(mutationId or "None"))
end

-- Bar text after "POP": "14/20" on the first tiers (easier for kids), "37%" after.
function BlobMath.PopLabel(mass: number, tier: number, bigBangs: number?): string
	local goal = BlobMath.PopMass(tier, bigBangs)
	local shown = if mass ~= mass then 0 else math.clamp(math.floor(mass), 0, goal)
	if BlobMath.LadderTier(tier) <= Config.PopBarCountMaxTier then
		return tostring(shown) .. "/" .. tostring(goal)
	end
	return tostring(math.floor(shown / goal * 100)) .. "%"
end

-- Coins the player would earn by throwing for `seconds` (Coin Pile: 300 s; coin packs: longer).
function BlobMath.CoinPileAmount(
	tier: number,
	foodLevel: number,
	armLevel: number,
	seconds: number?
): number
	local food = Config.Foods[math.clamp(math.floor(foodLevel), 1, #Config.Foods)]
	local cooldown = Config.ArmCooldowns[math.clamp(math.floor(armLevel), 1, #Config.ArmCooldowns)]
	if not food or not cooldown or cooldown <= 0 then
		return 0
	end
	local coinsPerThrow = math.floor(food.Coins * BlobMath.CoinMultiplier(tier))
	return math.floor(coinsPerThrow * (seconds or Config.CoinPileIncomeSeconds) / cooldown)
end

return table.freeze(BlobMath)
