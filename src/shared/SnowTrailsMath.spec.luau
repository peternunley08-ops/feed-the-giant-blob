--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SnowTrailsMath.spec"])()

local SnowTrailsMath = require(script.Parent.SnowTrailsMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-5
end

return function()
	-- Alternating side: flips cleanly between -1 (left) and 1 (right).
	assert(SnowTrailsMath.nextSide(-1) == 1, "left should flip to right")
	assert(SnowTrailsMath.nextSide(1) == -1, "right should flip to left")

	-- Stride spacing: accumulates horizontal travel only (Y ignored), stamps on crossing stride.
	local stamp, carry, side = SnowTrailsMath.advanceStride(0, Vector3.new(1, 5, 0), 2.5, 1)
	assert(not stamp and near(carry, 1) and side == 1, "partial stride should not stamp")
	stamp, carry, side = SnowTrailsMath.advanceStride(carry, Vector3.new(2, 0, 0), 2.5, side)
	assert(stamp and near(carry, 0.5) and side == -1, "crossing stride should stamp and flip side")
	stamp, carry, side = SnowTrailsMath.advanceStride(carry, Vector3.new(2, 0, 0), 2.5, side)
	assert(stamp and near(carry, 0) and side == 1, "second stride should flip back to right")

	-- Teleport jump: stamps once and drops excess carry instead of carrying a huge remainder.
	stamp, carry, side = SnowTrailsMath.advanceStride(0, Vector3.new(50, 0, 0), 2.5, 1)
	assert(stamp and carry == 0 and side == -1, "teleport should reset carry")

	-- Side offset and ground alignment: left/right sit on opposite sides along the walk normal.
	local leftCf = SnowTrailsMath.footprintCFrame(
		Vector3.new(0, 0, 0),
		Vector3.yAxis,
		Vector3.new(0, 0, -1),
		-1,
		0.5,
		0.02
	)
	local rightCf = SnowTrailsMath.footprintCFrame(
		Vector3.new(0, 0, 0),
		Vector3.yAxis,
		Vector3.new(0, 0, -1),
		1,
		0.5,
		0.02
	)
	assert(near(leftCf.Position.X, -0.5) and near(rightCf.Position.X, 0.5), "side offset wrong")
	assert(near(leftCf.Position.Y, 0.02), "ground lift wrong")
	assert(leftCf.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.999, "facing should match walk dir")

	-- Sloped ground: UpVector matches the hit normal and LookVector stays tangent to the slope.
	local slopeNormal = Vector3.new(0, 1, 0.5).Unit
	local slopeCf = SnowTrailsMath.footprintCFrame(
		Vector3.zero,
		slopeNormal,
		Vector3.new(1, 0, 0),
		1,
		0.5,
		0.02
	)
	assert(slopeCf.UpVector:Dot(slopeNormal) > 0.999, "slope up vector mismatch")
	assert(math.abs(slopeCf.LookVector:Dot(slopeNormal)) < 1e-5, "look not tangent to slope")

	-- Fade curve: starts at base, ends at 1, clamped outside bounds, monotonically increasing.
	assert(near(SnowTrailsMath.fadeTransparency(0, 8, 0.25), 0.25), "fresh transparency wrong")
	assert(near(SnowTrailsMath.fadeTransparency(-2, 8, 0.25), 0.25), "negative age not clamped")
	assert(near(SnowTrailsMath.fadeTransparency(8, 8, 0.25), 1), "expired print not invisible")
	assert(near(SnowTrailsMath.fadeTransparency(20, 8, 0.25), 1), "past-end age not clamped")
	local prev = 0
	for step = 0, 16 do
		local tr = SnowTrailsMath.fadeTransparency(step * 0.5, 8, 0.25)
		assert(tr >= prev - 1e-9, "fade curve dropped")
		prev = tr
	end

	-- Lake circle check: ignores Y, includes boundary, excludes outside.
	local lake = Vector3.new(-214, 0, -88)
	assert(SnowTrailsMath.inCircle(Vector3.new(-214, 5, -88), lake, 26), "center should be inside")
	assert(SnowTrailsMath.inCircle(Vector3.new(-188, 0, -88), lake, 26), "edge should be inside")
	assert(not SnowTrailsMath.inCircle(Vector3.new(-180, 0, -88), lake, 26), "outside flagged in")
end
