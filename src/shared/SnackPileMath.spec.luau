--!strict

local Config = require(script.Parent.Config)
local MapRegionsMath = require(script.Parent.MapRegionsMath)
local SnackPileMath = require(script.Parent.SnackPileMath)

return function()
	local reach = Config.SnackPiles.Reach
	assert(not SnackPileMath.CanAttack(0, 0, 1, reach), "an empty team cannot attack")
	assert(not SnackPileMath.CanAttack(15, 16, 1, reach), "area requires enough Power")
	assert(SnackPileMath.CanAttack(16, 16, reach, reach), "gate and reach are inclusive")
	assert(not SnackPileMath.CanAttack(16, 16, reach + 0.01, reach), "cannot attack outside reach")
	assert(SnackPileMath.Damage(10, 8, 0.5) == 6, "team Power is damage per second")
	assert(SnackPileMath.Damage(10, 16, 1) == 0, "remaining HP never goes negative")
	local lastHP, lastCoins = 0, 0
	local areas = Config.SnackPiles.Areas :: { [string]: typeof(Config.SnackPiles.Areas.BlobPlaza) }
	for _, region in Config.MapRegions.List do
		local area = areas[region.Id]
		assert(area and #area.Spots >= 2, "each region has two piles")
		assert(area.HP > lastHP and area.Coins > lastCoins, "later areas are tougher and pay more")
		lastHP, lastCoins = area.HP, area.Coins
		for _, spot in area.Spots do
			assert(MapRegionsMath.atPosition(spot).Id == region.Id, "pile belongs to its region")
		end
	end
end
