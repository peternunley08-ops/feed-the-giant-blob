--!strict

local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local Config = require(script.Parent.Config)

local hunt = Config.SnowflakeHunt
local COUNT = hunt.Count

local SnowflakeHuntMath = {}

function SnowflakeHuntMath.worldPositions(center: Vector3): { Vector3 }
	local slots = ChristmasVillageLayout.cottageSlots(center)
	local pond = center + Vector3.new(18, 0, -14)
	return {
		Vector3.new(-18, 2.2, 28),
		Vector3.new(22, 2.5, -18),
		-- Outside the tree's lowest tier (14 wide), not buried in it.
		center + Vector3.new(9, 3.2, 0),
		pond + Vector3.new(2, 1.2, 2),
		center + Vector3.new(6, 2.2, 22),
		center + Vector3.new(-20, 3.5, 12),
		-- Above the cottage roof ridge (about h + 2, h up to 4.7) so the flake is visible.
		slots[1].position + Vector3.new(0, 7.5, 0),
		slots[3].position + Vector3.new(0, 7.5, 0),
		slots[5].position + Vector3.new(0, 7.5, 0),
		center + Vector3.new(30, 3, 36),
	}
end

function SnowflakeHuntMath.validIndex(index: number): boolean
	return typeof(index) == "number" and index % 1 == 0 and index >= 1 and index <= COUNT
end

function SnowflakeHuntMath.isCollected(mask: number, index: number): boolean
	return bit32.btest(mask, bit32.lshift(1, index - 1))
end

function SnowflakeHuntMath.collect(mask: number, index: number): number
	return bit32.bor(mask, bit32.lshift(1, index - 1))
end

function SnowflakeHuntMath.collectedCount(mask: number): number
	local total = 0
	for i = 1, COUNT do
		if SnowflakeHuntMath.isCollected(mask, i) then
			total += 1
		end
	end
	return total
end

function SnowflakeHuntMath.isComplete(mask: number): boolean
	return SnowflakeHuntMath.collectedCount(mask) >= COUNT
end

return table.freeze(SnowflakeHuntMath)
