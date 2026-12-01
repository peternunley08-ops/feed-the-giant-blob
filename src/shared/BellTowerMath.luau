--!strict
-- Pure math for the village bell tower (issue #237): clock hand angles, which hour just
-- struck, how many chimes it rings, and the damped swing of the bell.

local HOURS_PER_DAY = 24
local HOURS_PER_FACE = 12

local BellTowerMath = {}

-- Hour and minute hand angles in degrees, clockwise from 12, for a Lighting.ClockTime.
function BellTowerMath.handAngles(clockTime: number): (number, number)
	local t = clockTime % HOURS_PER_DAY
	return (t % HOURS_PER_FACE) / HOURS_PER_FACE * 360, (t % 1) * 360
end

-- Chimes for an hour 0-23, 12-hour style: 0 and 12 ring twelve.
function BellTowerMath.chimeCount(hour: number): number
	local h = math.floor(hour) % HOURS_PER_FACE
	return if h == 0 then HOURS_PER_FACE else h
end

-- The hour (0-23) that struck between two clock readings, or nil. Time moves forward and wraps
-- past 24, so a big jump rings only the hour it landed on. A reading that moves back (or a jump
-- of more than half a day, which the sky never makes) is jitter and rings nothing.
function BellTowerMath.struckHour(prev: number, now: number): number?
	if (now - prev) % HOURS_PER_DAY > HOURS_PER_DAY / 2 then
		return nil
	end
	local hour = math.floor(now % HOURS_PER_DAY)
	if hour == math.floor(prev % HOURS_PER_DAY) then
		return nil
	end
	return hour
end

-- Bell swing angle in degrees, `elapsed` seconds after a chime: a sway that dies away.
function BellTowerMath.swing(
	elapsed: number,
	degrees: number,
	hz: number,
	settleSeconds: number
): number
	if elapsed < 0 then
		return 0
	end
	return degrees * math.exp(-elapsed / settleSeconds) * math.sin(2 * math.pi * hz * elapsed)
end

-- True when at least `gap` seconds have passed since the last chime sequence started.
function BellTowerMath.canRing(now: number, lastRing: number, gap: number): boolean
	return now - lastRing >= gap
end

return BellTowerMath
