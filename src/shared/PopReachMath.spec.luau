--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["PopReachMath.spec"])()

local Config = require(script.Parent.Config)
local canPop = require(script.Parent.PopReachMath).canPop

return function()
	local anchor = Vector3.zero
	local button = Vector3.new(-12, 0, 0)
	local right = Vector3.xAxis
	local left = -right

	-- PlotSpawn is 48 studs from the anchor and eight studs wide.
	local edge = Vector3.new(44, 3, 0)
	assert(Config.PopReach.PromptRange < (edge - button).Magnitude, "hide at spawn edge")
	assert(not canPop(edge, left, anchor, button), "deny at spawn edge")
	assert(Config.PopPromptHoldSeconds > 0, "require a hold")

	assert(canPop(Vector3.new(15, 3, 0), left, anchor, button), "blob only")
	assert(canPop(Vector3.new(-22, 0, 0), right, anchor, button), "button boundary")
	assert(not canPop(Vector3.new(-22.1, 0, 0), right, anchor, button), "outside button range")
	assert(not canPop(Vector3.new(8, 3, 0), right, anchor, button), "facing away")
	assert(not canPop(Vector3.new(-1, 0, 0), left, anchor, button), "cannot mix targets")
	assert(not canPop(anchor, Vector3.yAxis, anchor, button), "vertical look")
	assert(not canPop(anchor, left, anchor, button), "no horizontal direction")
	assert(canPop(8 * right, Vector3.new(-1, 5, 1), anchor, button), "ignore pitch")
	assert(not canPop(8 * right, Vector3.new(-1, 0, 2), anchor, button), "too oblique")
end
