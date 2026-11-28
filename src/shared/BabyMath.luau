--!strict

local Config = require(script.Parent.Config)

local BabyMath = {}

function BabyMath.GetRarity(rarityId: string)
	for _, rarity in Config.BabyRarities do
		if rarity.Id == rarityId then
			return rarity
		end
	end
	return nil
end

function BabyMath.FindBaby(babyId: string)
	for _, rarity in Config.BabyRarities do
		if table.find(rarity.Babies, babyId) then
			return rarity
		end
	end
	return nil
end

function BabyMath.ValidateOdds(): number
	local total = 0
	for _, rarity in Config.BabyRarities do
		total += rarity.Odds
	end
	return total
end

local totalWeight = BabyMath.ValidateOdds()

function BabyMath.RollEgg(rng: Random): (string, string)
	local roll = rng:NextNumber(0, totalWeight)
	for index, rarity in Config.BabyRarities do
		if roll < rarity.Odds or index == #Config.BabyRarities then
			return rarity.Id, rarity.Babies[rng:NextInteger(1, #rarity.Babies)]
		end
		roll -= rarity.Odds
	end
	error("BabyRarities must contain at least one rarity")
end

return table.freeze(BabyMath)
