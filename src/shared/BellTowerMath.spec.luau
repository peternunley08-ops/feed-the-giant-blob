--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["BellTowerMath.spec"])()

local BellTowerMath = require(script.Parent.BellTowerMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

return function()
	-- Hands: 3:30 -> hour hand halfway between 3 and 4, minute hand straight down.
	local hourDeg, minuteDeg = BellTowerMath.handAngles(3.5)
	assert(near(hourDeg, 105) and near(minuteDeg, 180), "3:30 hands")
	hourDeg, minuteDeg = BellTowerMath.handAngles(15)
	assert(near(hourDeg, 90) and near(minuteDeg, 0), "15:00 shows 3 on a 12-hour face")
	hourDeg = BellTowerMath.handAngles(24.25)
	assert(near(hourDeg, 7.5), "clock times past 24 wrap")

	-- Chimes: 12-hour style.
	assert(
		BellTowerMath.chimeCount(0) == 12 and BellTowerMath.chimeCount(12) == 12,
		"midnight, noon"
	)
	assert(BellTowerMath.chimeCount(1) == 1 and BellTowerMath.chimeCount(15) == 3, "pm hours")
	assert(BellTowerMath.chimeCount(23) == 11, "23:00 rings eleven")

	-- Strikes: only when the hour changes, once, wrapping past 24.
	assert(BellTowerMath.struckHour(3.1, 3.9) == nil, "same hour")
	assert(BellTowerMath.struckHour(3.9, 4.1) == 4, "next hour")
	assert(BellTowerMath.struckHour(23.9, 0.1) == 0, "wraps past midnight")
	assert(BellTowerMath.struckHour(14.5, 17.6) == 17, "big jump rings the landing hour once")
	assert(BellTowerMath.struckHour(21, 27.5) == 3, "mood jump through midnight")
	assert(BellTowerMath.struckHour(4.1, 3.9) == nil, "going backward rings nothing")
	assert(BellTowerMath.struckHour(5, 5) == nil, "standing still")

	-- Ring gap: first ring always allowed, then one sequence per gap.
	assert(BellTowerMath.canRing(0, -math.huge, 60), "first ring")
	assert(not BellTowerMath.canRing(30, 0, 60) and BellTowerMath.canRing(60, 0, 60), "gap")

	-- Swing: still at the start, bigger early than late, and settles.
	assert(
		BellTowerMath.swing(0, 16, 1.7, 1.1) == 0 and BellTowerMath.swing(-1, 16, 1.7, 1.1) == 0,
		"rest"
	)
	local peak = math.abs(BellTowerMath.swing(1 / (4 * 1.7), 16, 1.7, 1.1))
	assert(peak > 10 and peak < 16, "first quarter swing is near full")
	assert(math.abs(BellTowerMath.swing(10, 16, 1.7, 1.1)) < 0.01, "settles")
end
