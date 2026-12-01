--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SnowTrailsMath.spec"])()

local Config = require(script.Parent.Config)
local SnowTrailsMath = require(script.Parent.SnowTrailsMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-5
end

local function finiteVec(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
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

	-- footprintCFrame fallback 1: zero-length normal falls back to world Y without NaNs.
	local zeroNormCf = SnowTrailsMath.footprintCFrame(
		Vector3.zero,
		Vector3.zero,
		Vector3.new(0, 0, -1),
		1,
		0.5,
		0.02
	)
	assert(finiteVec(zeroNormCf.Position) and finiteVec(zeroNormCf.LookVector), "zero normal NaN")
	assert(zeroNormCf.UpVector:Dot(Vector3.yAxis) > 0.999, "zero normal should fall back to +Y")
	assert(zeroNormCf.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.999, "zero normal facing wrong")
	assert(
		near(zeroNormCf.Position.X, 0.5) and near(zeroNormCf.Position.Y, 0.02),
		"zero normal pos"
	)

	-- footprintCFrame fallback 2: moveDir parallel to normal picks a valid tangent (flat & sloped).
	local parFlatCf =
		SnowTrailsMath.footprintCFrame(Vector3.zero, Vector3.yAxis, Vector3.yAxis, 1, 0.5, 0.02)
	assert(finiteVec(parFlatCf.Position) and finiteVec(parFlatCf.LookVector), "parallel flat NaN")
	assert(parFlatCf.UpVector:Dot(Vector3.yAxis) > 0.999, "parallel flat up mismatch")
	assert(near(parFlatCf.LookVector.Magnitude, 1), "parallel flat look not unit")
	assert(math.abs(parFlatCf.LookVector:Dot(Vector3.yAxis)) < 1e-5, "parallel flat not tangent")

	local parSideCf =
		SnowTrailsMath.footprintCFrame(Vector3.zero, Vector3.xAxis, Vector3.xAxis, -1, 0.5, 0.02)
	assert(finiteVec(parSideCf.Position) and finiteVec(parSideCf.LookVector), "parallel side NaN")
	assert(parSideCf.UpVector:Dot(Vector3.xAxis) > 0.999, "parallel side up mismatch")
	assert(near(parSideCf.LookVector.Magnitude, 1), "parallel side look not unit")
	assert(math.abs(parSideCf.LookVector:Dot(Vector3.xAxis)) < 1e-5, "parallel side not tangent")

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

	-- Circle helper & ice exclusion: lake main circle, second ice lobe, and village plaza pond.
	local lake = Config.Season.Scenes.Lake
	local village = Config.Season.Village
	local lobeCenter = lake.Center + lake.LobeOffset * lake.Radius
	local lobeRadius = lake.Radius * lake.LobeRadiusScale
	local pondCenter = village.Center + village.PondOffset

	-- Lake main circle: ignores Y, includes boundary, excludes outside.
	assert(
		SnowTrailsMath.inCircle(lake.Center + Vector3.new(0, 5, 0), lake.Center, lake.Radius),
		"lake center should be inside"
	)
	assert(
		SnowTrailsMath.isOnIce(lake.Center + Vector3.new(0, 5, 0)),
		"lake center should be on ice"
	)
	assert(
		SnowTrailsMath.isOnIce(lake.Center + Vector3.new(-lake.Radius, 0, 0)),
		"lake west edge should be on ice"
	)
	assert(
		not SnowTrailsMath.isOnIce(lake.Center + Vector3.new(-(lake.Radius + 1), 0, 0)),
		"outside lake west edge flagged on ice"
	)

	-- Lake second ice lobe: point outside main circle but inside the lobe must count as ice.
	local lobeTip = lobeCenter + Vector3.new(lobeRadius * 0.75, 0, 0)
	assert(
		not SnowTrailsMath.inCircle(lobeTip, lake.Center, lake.Radius),
		"test point should lie outside the main lake circle"
	)
	assert(SnowTrailsMath.isOnIce(lobeTip), "second ice lobe point should be on ice")
	assert(
		not SnowTrailsMath.isOnIce(lobeCenter + Vector3.new(lobeRadius + 1, 0, 0)),
		"outside second ice lobe flagged on ice"
	)

	-- Village plaza pond: center (ignoring Y), edge, just outside, and village center.
	assert(
		SnowTrailsMath.isOnIce(pondCenter + Vector3.new(0, 4, 0)),
		"village pond center should be on ice"
	)
	assert(
		SnowTrailsMath.isOnIce(pondCenter + Vector3.new(village.PondRadius, 0, 0)),
		"village pond edge should be on ice"
	)
	assert(
		not SnowTrailsMath.isOnIce(pondCenter + Vector3.new(village.PondRadius + 1, 0, 0)),
		"outside village pond flagged on ice"
	)
	assert(not SnowTrailsMath.isOnIce(village.Center), "village center should not be on ice")

	-- Custom disc list override works independently of map Config.
	local customDiscs = { { center = Vector3.new(10, 0, 20), radius = 4 } }
	assert(SnowTrailsMath.isOnIce(Vector3.new(13, 0, 20), customDiscs), "custom disc inside")
	assert(not SnowTrailsMath.isOnIce(Vector3.new(15, 0, 20), customDiscs), "custom disc outside")
end
