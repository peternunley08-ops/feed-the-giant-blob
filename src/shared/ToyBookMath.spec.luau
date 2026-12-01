--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["ToyBookMath.spec"])()

local Config = require(script.Parent.Config)
local ToyBookMath = require(script.Parent.ToyBookMath)

return function()
	local CFG = Config.Season.ToyBook
	local function near(a: number, b: number, label: string)
		assert(math.abs(a - b) < 1e-4, ("%s: expected %s, got %s"):format(label, b, a))
	end

	-- 1. The engine completes one lap per LapSeconds; later cars trail by index * spacing.
	near(ToyBookMath.carAngle(CFG.TrainLapSeconds, CFG.TrainLapSeconds, 0.5, 0), 2 * math.pi, "lap")
	near(ToyBookMath.carAngle(0, CFG.TrainLapSeconds, 0.5, 2), -1, "trailing car")
	near(ToyBookMath.carAngle(5, 0, 0.5, 1), -0.5, "no lap time stays put")

	-- 2. Ring points sit on the circle and the tangent is a unit vector perpendicular to the radius.
	for step = 0, 7 do
		local angle = step / 8 * 2 * math.pi
		local p, tan = ToyBookMath.ringPoint(CFG.TrainCenter, CFG.TrainRadius, angle)
		near((p - CFG.TrainCenter).Magnitude, CFG.TrainRadius, "on the ring")
		near(tan.Magnitude, 1, "unit tangent")
		near(tan:Dot(p - CFG.TrainCenter), 0, "tangent is perpendicular")
	end

	-- 3. Pulse is 0 at both ends, 1 through the hold, and rises monotonically over the ramp.
	near(ToyBookMath.pulse(0, CFG.JackRamp), 0, "pulse start")
	near(ToyBookMath.pulse(1, CFG.JackRamp), 0, "pulse end")
	near(ToyBookMath.pulse(0.5, CFG.JackRamp), 1, "pulse hold")
	local prev = 0
	for step = 1, 10 do
		local v = ToyBookMath.pulse(step / 10 * CFG.SecretRamp, CFG.SecretRamp)
		assert(v >= prev, "pulse rises")
		prev = v
	end
	near(ToyBookMath.pulse(0.3, 0), 1, "zero ramp does not divide by zero")

	-- 4. Wobble settles to exactly 0 outside the shake and never exceeds the amplitude.
	near(ToyBookMath.wobble(0, CFG.GlobeSeconds, CFG.GlobeShake), 0, "wobble start")
	near(ToyBookMath.wobble(CFG.GlobeSeconds, CFG.GlobeSeconds, CFG.GlobeShake), 0, "wobble end")
	for step = 1, 40 do
		local w = ToyBookMath.wobble(step / 40 * CFG.GlobeSeconds, CFG.GlobeSeconds, CFG.GlobeShake)
		assert(math.abs(w) <= CFG.GlobeShake, "wobble within amplitude")
	end

	-- 5. Culling distance is inclusive.
	local edge = Vector3.new(CFG.CullDistance, 0, 0)
	assert(ToyBookMath.withinDistance(Vector3.zero, edge, CFG.CullDistance), "edge is inside")
	assert(
		not ToyBookMath.withinDistance(Vector3.zero, edge + Vector3.xAxis, CFG.CullDistance),
		"past the edge is outside"
	)
end
