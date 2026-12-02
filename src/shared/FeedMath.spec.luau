--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["FeedMath.spec"])()

local FeedMath = require(script.Parent.FeedMath)

return function()
	local M = FeedMath
	local player = Vector3.new(0, 3, 0)

	-- A small blob (radius 3): the reach is about the old 60 studs.
	assert(M.InRange(player, Vector3.new(62, 3, 0), 3, 60), "small blob just in reach")
	assert(not M.InRange(player, Vector3.new(64, 3, 0), 3, 60), "small blob just out of reach")

	-- A full tier-6 blob (14x, radius 42): its centre sits high and far, but a player
	-- standing beside it is still in reach (issue #280).
	local bigCenter = Vector3.new(0, 43.2, 70)
	assert(M.InRange(player, bigCenter, 42, 60), "beside a giant blob counts")
	assert(M.InRange(Vector3.new(0, 3, -20), bigCenter, 42, 60), "a step further back counts")
	assert(not M.InRange(Vector3.new(0, 3, -60), bigCenter, 42, 60), "far away still misses")

	-- Standing inside the ball is in reach; a bad negative radius never widens the range.
	assert(M.InRange(bigCenter, bigCenter, 42, 60), "inside the blob counts")
	assert(not M.InRange(player, Vector3.new(61, 3, 0), -100, 60), "negative radius ignored")
	print("FeedMath.spec: passed")
end
