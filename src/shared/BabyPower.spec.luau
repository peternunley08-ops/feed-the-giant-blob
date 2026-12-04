--!strict

local BabyMath = require(script.Parent.BabyMath)
local Config = require(script.Parent.Config)

return function()
	local config = Config.BabyPower
	local starter: BabyMath.PoweredBaby = { InstanceId = "a", Rarity = "Common" }
	local rare: BabyMath.PoweredBaby = { InstanceId = "b", Rarity = "Rare" }
	assert(BabyMath.Level(starter.Feedings) == 1, "older babies start at level one")
	assert(BabyMath.Power(rare) > BabyMath.Power(starter), "rarer babies start stronger")
	assert(
		BabyMath.Level(config.DeliveriesPerLevel - 1) == 1,
		"partial progress stays at level one"
	)
	starter.Feedings = config.DeliveriesPerLevel
	assert(BabyMath.Level(starter.Feedings) == 2, "completed deliveries level a baby")
	assert(
		BabyMath.Power(starter) == config.Rarity.Common + config.PowerPerLevel,
		"level adds power"
	)
	assert(BabyMath.Level(math.huge) == 1 and BabyMath.Level(-1) == 1, "bad saves are safe")
	assert(BabyMath.Level(1e6) == config.MaxLevel, "level stays capped")
	assert(
		BabyMath.TeamPower({ starter, rare }, { "a" }) == BabyMath.Power(starter),
		"only equipped power counts"
	)
	assert(BabyMath.TeamPower({ starter, rare }, {}) == 0, "empty team has zero power")
	local regularPower = BabyMath.Power(starter)
	starter.Golden = true
	assert(BabyMath.Power(starter) == regularPower * 2, "Golden doubles leveled power")
	local copies: { BabyMath.MergeBaby } = {}
	for i = 1, config.GoldenCopies do
		table.insert(copies, { InstanceId = tostring(i), BabyId = "Dewdrop", Rarity = "Common" })
	end
	table.insert(copies, { InstanceId = "other", BabyId = "Puddle", Rarity = "Common" })
	table.insert(
		copies,
		{ InstanceId = "gold", BabyId = "Dewdrop", Rarity = "Common", Golden = true }
	)
	assert(
		#BabyMath.GoldenDonors(copies, { "1" }, copies[1]) == 4,
		"five regular copies are enough"
	)
	assert(
		#BabyMath.GoldenDonors(copies, { "1", "2" }, copies[1]) == 3,
		"equipped and other copies are kept"
	)
	assert(
		#BabyMath.GoldenDonors(copies, {}, copies[#copies]) == 0,
		"Golden upgrades cannot repeat"
	)
	for _, rarity in Config.BabyRarities do
		if rarity.Odds > 0 then
			assert(#rarity.Babies >= 3, "hatchable rarities have at least three species")
		end
	end
end
