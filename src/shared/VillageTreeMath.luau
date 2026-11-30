--!strict
-- Shared math for the Blobmas village tree goal (issue #134).

local Config = require(script.Parent.Config)

local VillageTreeMath = {}

function VillageTreeMath.throwTarget(playerCount: number): number
	local tree = Config.Season.Village.Tree
	local players = math.max(1, math.floor(playerCount))
	local scaled = tree.TreeTarget * tree.TargetPlayerFactor(players)
	return math.clamp(math.floor(scaled + 0.5), tree.TargetMin, tree.TargetMax)
end

return table.freeze(VillageTreeMath)
