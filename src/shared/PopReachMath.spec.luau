--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["PopReachMath.spec"])()

local Config = require(script.Parent.Config)
local PopReachMath = require(script.Parent.PopReachMath)
local canPop = PopReachMath.canPop

return function()
	local anchor = Vector3.zero
	local button = Vector3.new(-12, 0, 0)
	local small = Vector3.one * Config.BlobBaseSize * Config.MaxScaleByTier[1]
	local right = Vector3.xAxis
	local left = -right

	-- PlotSpawn is 48 studs from the anchor and eight studs wide.
	local edge = Vector3.new(44, 3, 0)
	for tier, scale in Config.MaxScaleByTier do
		local size = Vector3.one * Config.BlobBaseSize * scale
		assert(
			PopReachMath.promptRange(size) < (edge - button).Magnitude,
			`hide at spawn edge, tier {tier}`
		)
		assert(not canPop(edge, left, anchor, button, size), `deny at spawn edge, tier {tier}`)
		-- A full blob of every tier can be popped by someone standing outside its skin.
		local outside = Vector3.new(size.X / 2 + 0.5, 0, 0)
		assert(canPop(outside, left, anchor, button, size), `reach from outside, tier {tier}`)
	end
	assert(Config.PopPromptHoldSeconds > 0, "require a hold")

	assert(canPop(Vector3.new(15, 3, 0), left, anchor, button, small), "blob only")
	assert(canPop(Vector3.new(-22, 0, 0), right, anchor, button, small), "button boundary")
	assert(
		not canPop(Vector3.new(-22.1, 0, 0), right, anchor, button, small),
		"outside button range"
	)
	assert(not canPop(Vector3.new(8, 3, 0), right, anchor, button, small), "facing away")
	assert(not canPop(Vector3.new(-1, 0, 0), left, anchor, button, small), "cannot mix targets")
	assert(not canPop(anchor, Vector3.yAxis, anchor, button, small), "vertical look")
	assert(not canPop(anchor, left, anchor, button, small), "no horizontal direction")
	assert(canPop(8 * right, Vector3.new(-1, 5, 1), anchor, button, small), "ignore pitch")
	assert(not canPop(8 * right, Vector3.new(-1, 0, 2), anchor, button, small), "too oblique")
end
