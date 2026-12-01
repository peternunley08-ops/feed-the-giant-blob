--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SnowballMath.spec"])()

local SnowballMath = require(script.Parent.SnowballMath)

return function()
	local M = SnowballMath
	local origin = Vector3.new(10, 3, 10)

	-- Aim validation: type, finiteness, range.
	assert(M.validAim(Vector3.new(30, 0, 10), origin, 60), "a near point is fine")
	assert(not M.validAim(Vector3.new(200, 0, 10), origin, 60), "too far is refused")
	assert(not M.validAim(Vector3.new(0 / 0, 0, 0), origin, 60), "NaN is refused")
	assert(not M.validAim(Vector3.new(math.huge, 0, 0), origin, 60), "infinity is refused")
	assert(not M.validAim("10,0,10", origin, 60), "a string is refused")
	assert(not M.validAim(nil, origin, 60), "nil is refused")
	assert(not M.validAim(CFrame.new(), origin, 60), "a CFrame is refused")

	-- Clamp keeps a far point on the edge of the range, and leaves a near one alone.
	local near = Vector3.new(20, 3, 10)
	assert(M.clampAim(origin, near, 60) == near, "near point unchanged")
	local clamped = M.clampAim(origin, Vector3.new(1000, 3, 10), 60)
	assert(
		(clamped - origin).Magnitude <= 60 + 1e-4 and clamped.X > origin.X,
		"far point pulled in"
	)

	-- Cooldown and counts.
	assert(M.canAct(nil, 5, 1) and not M.canAct(5, 5.5, 1) and M.canAct(5, 6, 1), "cooldown")
	assert(M.addCount(9, 2, 10) == 10 and M.addCount(2, 2, 10) == 4, "held count caps at the max")
	assert(M.canLaunch(0, 0, 4, 40) and not M.canLaunch(4, 10, 4, 40), "per-player cap")
	assert(not M.canLaunch(0, 40, 4, 40), "total cap")

	-- The arc lands on the aim point after its flight time.
	local start, aim, gravity = Vector3.new(0, 5, 0), Vector3.new(40, 0, 30), 196.2
	local v, seconds = M.launchVelocity(start, aim, 50, gravity, 0.3, 3)
	local landed = start + v * seconds + Vector3.new(0, -gravity / 2 * seconds * seconds, 0)
	assert((landed - aim).Magnitude < 1e-3, "the arc lands on the aim")
	assert(
		math.abs(seconds - (aim - start).Magnitude / 50) < 1e-6,
		"flight time is distance / speed"
	)
	local _, shortSeconds =
		M.launchVelocity(start, start + Vector3.new(1, 0, 0), 50, gravity, 0.3, 3)
	assert(shortSeconds == 0.3, "a very close target still flies the minimum time")
	local _, longSeconds =
		M.launchVelocity(start, start + Vector3.new(900, 0, 0), 50, gravity, 0.3, 3)
	assert(longSeconds == 3, "a very far target is capped")
	print("SnowballMath.spec: passed")
end
