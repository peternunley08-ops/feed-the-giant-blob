--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["WishLanternMath.spec"])()

local WishLanternMath = require(script.Parent.WishLanternMath)

local FLIGHT: WishLanternMath.FlightCfg = {
	MinSeconds = 40,
	MaxSeconds = 60,
	RiseStuds = 80,
	DriftStuds = 150,
	AimAt = Vector3.zero,
	HeadingSpreadDeg = 35,
	LiftSeconds = 4,
	SwayStuds = 3,
	SwayRate = 0.9,
	BobStuds = 0.6,
	BobRate = 1.7,
	RollDeg = 8,
}
local BASKET: WishLanternMath.BasketCfg = {
	DockAngle = 140,
	DockLength = 12,
	ShoreGap = 3,
	BasketX = -1,
	BasketInset = 2,
	DeckTop = 1,
}

return function()
	local M = WishLanternMath

	-- Colors: only whole numbers that name a preset.
	assert(M.validColor(1, 4) and M.validColor(4, 4), "first and last preset are valid")
	assert(not M.validColor(0, 4) and not M.validColor(5, 4), "out of range is rejected")
	assert(not M.validColor(1.5, 4), "fractions are rejected")
	assert(
		not M.validColor(0 / 0, 4) and not M.validColor(math.huge, 4),
		"NaN and inf are rejected"
	)
	assert(not M.validColor("2", 4) and not M.validColor(nil, 4), "wrong types are rejected")

	-- Cooldown and reach.
	assert(M.canRelease(nil, 5, 20), "first release is allowed")
	assert(not M.canRelease(10, 29.9, 20), "inside the cooldown is refused")
	assert(M.canRelease(10, 30, 20), "after the cooldown is allowed")
	assert(M.withinReach(Vector3.zero, Vector3.new(16, 0, 0), 16), "exactly at reach is allowed")
	assert(not M.withinReach(Vector3.zero, Vector3.new(16.1, 0, 0), 16), "beyond reach is refused")

	-- Live cap: expired lanterns leave first, then the oldest is dropped.
	local live, dropped = M.admit({}, { seed = 1, endsAt = 100 }, 0, 2)
	live, dropped = M.admit(live, { seed = 2, endsAt = 110 }, 1, 2)
	assert(#live == 2 and dropped == nil, "under the cap nothing is dropped")
	live, dropped = M.admit(live, { seed = 3, endsAt = 120 }, 2, 2)
	assert(#live == 2 and dropped == 1 and live[1].seed == 2, "a full list drops the oldest")
	live, dropped = M.admit(live, { seed = 4, endsAt = 130 }, 115, 2)
	assert(#live == 2 and dropped == nil and live[1].seed == 3, "expired ones make room first")

	-- Flight: the same seed gives the same path, inside the configured bounds.
	local start = Vector3.new(-214, 3, -88)
	local a, b = M.flight(77, start, FLIGHT), M.flight(77, start, FLIGHT)
	assert(a.duration == b.duration and a.heading == b.heading, "same seed, same flight")
	assert(a.duration >= 40 and a.duration <= 60, "duration stays in range")
	assert(
		math.abs(a.heading.Magnitude - 1) < 1e-4 and a.heading.Y == 0,
		"heading is flat and unit"
	)
	local p0 = M.pose(a, start, 0, FLIGHT)
	assert((p0 - start).Magnitude < 1e-4, "the lantern starts at the basket")
	local pEnd = M.pose(a, start, a.duration, FLIGHT)
	assert(pEnd.Y - start.Y > 70, "it rises across the flight")
	assert(
		(Vector3.new(pEnd.X, 0, pEnd.Z) - Vector3.new(start.X, 0, start.Z)).Magnitude > 100,
		"it drifts across the village"
	)
	local toward = (FLIGHT.AimAt - start) * Vector3.new(1, 0, 1)
	assert(a.heading:Dot(toward.Unit) > math.cos(math.rad(36)), "it drifts toward the plaza")

	-- Fade.
	assert(M.fade(10, 50, 6) == 0 and M.fade(50, 50, 6) == 1, "bright, then gone at the end")
	assert(math.abs(M.fade(47, 50, 6) - 0.5) < 1e-6, "half faded halfway through the fade")

	-- The dock starts on the shore; the basket sits on the deck near the lake end.
	local center = Vector3.new(-214, 0, -88)
	local dock = M.dockCFrame(center, 26, 140, 3)
	assert(math.abs((dock.Position - center).Magnitude - 29) < 1e-4, "the dock starts on the shore")
	local basket = M.basketCFrame(center, 26, BASKET).Position
	assert(math.abs(basket.Y - 1) < 1e-4, "the basket rests on the deck top")
	assert(
		math.abs((basket - Vector3.new(center.X, 1, center.Z)).Magnitude - 19) < 0.1,
		"10 studs out"
	)
	print("WishLanternMath.spec: passed")
end
