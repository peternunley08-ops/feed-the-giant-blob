--!strict
-- Pure math for the toy workshop + bookshop props (issue #235): train on a circular track,
-- smooth open/close pulses, wobble, and distance culling.

local ToyBookMath = {}

-- Angle (radians) of car `index` (0 = engine) on the track `elapsed` seconds in; later cars trail.
function ToyBookMath.carAngle(
	elapsed: number,
	lapSeconds: number,
	spacing: number,
	index: number
): number
	local lap = if lapSeconds > 0 then elapsed / lapSeconds * 2 * math.pi else 0
	return lap - index * spacing
end

-- Point on a circle (room X, Z) and the unit direction of travel there (angle increasing).
function ToyBookMath.ringPoint(center: Vector2, radius: number, angle: number): (Vector2, Vector2)
	local c, s = math.cos(angle), math.sin(angle)
	return center + Vector2.new(c, s) * radius, Vector2.new(-s, c)
end

-- 0 outside u in (0, 1); eases up to 1 over the first `ramp` share, holds, then eases back down.
function ToyBookMath.pulse(u: number, ramp: number): number
	if u <= 0 or u >= 1 then
		return 0
	end
	local t = math.clamp(math.min(u, 1 - u) / math.max(ramp, 1e-6), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Damped shake: swings by up to `amplitude` and settles to exactly 0 at `duration`.
function ToyBookMath.wobble(elapsed: number, duration: number, amplitude: number): number
	if duration <= 0 or elapsed <= 0 or elapsed >= duration then
		return 0
	end
	local fade = 1 - elapsed / duration
	return amplitude * math.sin(elapsed * 20) * fade * fade
end

function ToyBookMath.withinDistance(a: Vector3, b: Vector3, maxDistance: number): boolean
	return (a - b).Magnitude <= maxDistance
end

return table.freeze(ToyBookMath)
