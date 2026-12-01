--!strict
-- Pure math for Blobmas village magic (issue #217): pentatonic bell pitches, curved orb
-- paths, market tree ornament placement, and the server-synced night sleigh parade.

local SkyMoods = require(script.Parent.SkyMoods)

export type OrbPath = { center: Vector3, radius: Vector2, freq: Vector3, phase: number }

local WonderMath = {}

function WonderMath.pentatonicSpeed(noteIndex: number, semitones: { number }, base: number): number
	local count = math.max(#semitones, 1)
	local zero = noteIndex - 1
	local steps = math.floor(zero / count) * 12 + (semitones[zero % count + 1] or 0)
	return base * (2 ^ (steps / 12))
end

-- Lissajous/sine path keeping Y strictly inside [center.Y + height.Min, center.Y + height.Max].
function WonderMath.orbPosition(path: OrbPath, height: NumberRange, t: number): Vector3
	local midY = (height.Min + height.Max) * 0.5
	local ampY = (height.Max - height.Min) * 0.5
	return Vector3.new(
		path.center.X + math.sin(t * path.freq.X + path.phase) * path.radius.X,
		path.center.Y + midY + math.sin(t * path.freq.Y + path.phase * 0.7) * ampY,
		path.center.Z + math.cos(t * path.freq.Z + path.phase * 1.3) * path.radius.Y
	)
end

-- Matches WinterScenes.buildMarket: local +X points away from origin, local +Z runs down the lane.
function WonderMath.marketTreeCenter(center: Vector3, length: number, offset: number): Vector3
	local flat = Vector3.new(center.X, 0, center.Z)
	local dir = if flat.Magnitude > 1e-4 then flat.Unit else Vector3.xAxis
	return center + Vector3.new(-dir.Z, 0, dir.X) * (length * 0.5 + offset)
end

-- shortcut: cfg tables are untyped (any), matching SkyMoods.pick; type if a second caller appears.
function WonderMath.ornamentOffset(index: number, w: any, t: number): (Vector3, number)
	local angle = (index - 1) / math.max(w.OrnamentCount, 1) * 2 * math.pi
	local band = ((index - 1) % 3) / 2
	local lo, hi = w.OrnamentHeight.Min + w.OrnamentBobAmp, w.OrnamentHeight.Max - w.OrnamentBobAmp
	local y = lo
		+ (hi - lo) * band
		+ math.sin(t * w.OrnamentBobSpeed + index * 1.1) * w.OrnamentBobAmp
	return Vector3.new(math.cos(angle) * w.OrnamentRadius, y, math.sin(angle) * w.OrnamentRadius),
		t * w.OrnamentSpinSpeed + angle
end

-- True when the interpolated shared sky ClockTime (matching WinterSky) falls in the night window.
function WonderMath.isNightMood(sky: any, now: number, startHour: number, endHour: number): boolean
	local from, to, alpha = SkyMoods.pick(sky.Moods, sky.HoldSeconds, sky.BlendSeconds, now)
	local toClock = if to.ClockTime < from.ClockTime then to.ClockTime + 24 else to.ClockTime
	local clock = (from.ClockTime + (toClock - from.ClockTime) * alpha) % 24
	return clock >= startHour or clock <= endHour
end

-- Returns 0..1 progress while a night sleigh parade is flying at server time `now`, else nil.
-- Flies only when both ends of the flight are night, so the sky can't turn to day mid-arc.
function WonderMath.paradeProgress(now: number, w: any, sky: any): number?
	local interval, duration = w.ParadeIntervalSeconds, w.ParadeDurationSeconds
	if interval <= 0 or duration <= 0 then
		return nil
	end
	local slotStart = math.floor(now / interval) * interval
	local elapsed = now - slotStart
	if elapsed < 0 or elapsed >= duration then
		return nil
	end
	local startHour, endHour = w.ParadeNightStartHour, w.ParadeNightEndHour
	if
		not WonderMath.isNightMood(sky, slotStart, startHour, endHour)
		or not WonderMath.isNightMood(sky, slotStart + duration, startHour, endHour)
	then
		return nil
	end
	return elapsed / duration
end

-- Studs from `localPoint` to a box of `size` centered on the origin (0 inside it).
function WonderMath.boxDistance(localPoint: Vector3, size: Vector3): number
	local h = size / 2
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -h.X, h.X),
		math.clamp(localPoint.Y, -h.Y, h.Y),
		math.clamp(localPoint.Z, -h.Z, h.Z)
	)
	return (localPoint - clamped).Magnitude
end

-- Which ornament a body touch rings: the held one while it stays in range (one chime per
-- contact), else the nearest in range, else nil. gaps[i] is ornament i's distance to the body.
function WonderMath.pickOrnament(gaps: { number }, held: number?, range: number): number?
	if held and gaps[held] and gaps[held] <= range then
		return held
	end
	local best: number?, bestGap = nil, range
	for i, gap in gaps do
		if gap <= bestGap then
			best, bestGap = i, gap
		end
	end
	return best
end

-- Position and unit forward direction along the sky arc at progress u in [0, 1].
function WonderMath.paradeArcPose(
	startPos: Vector3,
	endPos: Vector3,
	arcHeight: number,
	progress: number
): (Vector3, Vector3)
	local u = math.clamp(progress, 0, 1)
	local pos = startPos:Lerp(endPos, u) + Vector3.new(0, arcHeight * math.sin(math.pi * u), 0)
	local dir = (endPos - startPos) + Vector3.new(0, arcHeight * math.pi * math.cos(math.pi * u), 0)
	return pos, if dir.Magnitude > 1e-4 then dir.Unit else Vector3.zAxis
end

return table.freeze(WonderMath)
