--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SnowflakeHuntMath.spec"])()

local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local Config = require(script.Parent.Config)
local SnowflakeHuntMath = require(script.Parent.SnowflakeHuntMath)

return function()
	local center = Config.Season.Village.Center
	local positions = SnowflakeHuntMath.worldPositions(center)
	assert(#positions == Config.SnowflakeHunt.Count, "position count")
	for _, position in positions do
		assert(ChristmasVillageLayout.isInsideMap(position), "flake inside map")
	end

	local mask = 0
	assert(not SnowflakeHuntMath.isComplete(mask), "fresh profile incomplete")
	mask = SnowflakeHuntMath.collect(mask, 1)
	mask = SnowflakeHuntMath.collect(mask, 3)
	assert(SnowflakeHuntMath.collectedCount(mask) == 2, "count")
	assert(SnowflakeHuntMath.isCollected(mask, 1), "bit 1")
	assert(not SnowflakeHuntMath.isCollected(mask, 2), "bit 2 clear")
	for i = 1, Config.SnowflakeHunt.Count do
		mask = SnowflakeHuntMath.collect(mask, i)
	end
	assert(SnowflakeHuntMath.isComplete(mask), "full mask")

	print("SnowflakeHuntMath.spec: passed")
end
