--!strict
-- Pure math for leashed Blob Babies (issue #244): formation spots, orbit spots, smoothing,
-- home/away decision and far-away culling. Client visuals only; nothing here touches the server.

local LeashMath = {}

local EPSILON = 1e-4
local ORBIT_PADDING = 2
local ORBIT_SPEED = 0.35
local HOP_SPEED = 3
-- Pet spots for small lineups as { side, back } in follow distances (#361): 1 right behind,
-- 2 one each side, 3 a small triangle. 4 or more use the arc.
local FORMATIONS = {
	{ { 0, 1 } },
	{ { -0.8, 0.45 }, { 0.8, 0.45 } },
	{ { -0.75, 0.55 }, { 0, 1 }, { 0.75, 0.55 } },
}

-- Fraction of the gap to close this frame. Frame-rate independent (same result at 30 or 120 fps).
function LeashMath.smoothAlpha(k: number, dt: number): number
	return 1 - math.exp(-math.max(k, 0) * math.max(dt, 0))
end

-- World spot for pet `index` of `count` behind the owner: FORMATIONS for up to 3, else an arc
-- `followDistance` from the root with neighbours `arcStepDegrees` apart. Floats at `floatOffset`.
-- `look` only supplies the heading (flattened).
function LeashMath.followTarget(
	rootPos: Vector3,
	look: Vector3,
	index: number,
	count: number,
	followDistance: number,
	arcStepDegrees: number,
	floatOffset: number
): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > EPSILON then flat.Unit else Vector3.new(0, 0, -1)
	local right = forward:Cross(Vector3.yAxis)
	local formation = FORMATIONS[count]
	local spot = formation and formation[index]
	local angle = math.rad((index - (count + 1) / 2) * arcStepDegrees)
	local side = if spot then spot[1] else math.sin(angle)
	local back = if spot then spot[2] else math.cos(angle)
	return rootPos
		- forward * (back * followDistance)
		+ right * (side * followDistance)
		+ Vector3.new(0, floatOffset, 0)
end

-- When the server clears the pile, leave the target to the normal follow/orbit behavior.
function LeashMath.pileTarget(
	pile: Vector3?,
	index: number,
	count: number,
	radius: number,
	offsetY: number
): Vector3?
	if not pile then
		return nil
	end
	local angle = index * 2 * math.pi / count
	return pile + Vector3.new(math.cos(angle) * radius, offsetY, math.sin(angle) * radius)
end

-- Height added on top of the smoothed spot: hops while the owner walks, a gentle float at rest.
function LeashMath.lift(
	t: number,
	phase: number,
	ownerSpeed: number,
	minSpeed: number,
	hopHeight: number,
	hopSpeed: number,
	bobHeight: number,
	bobSpeed: number
): number
	if ownerSpeed > minSpeed then
		return math.abs(math.sin(t * hopSpeed + phase)) * hopHeight
	end
	return math.sin(t * bobSpeed + phase) * bobHeight
end

-- Offset from the blob Body centre for pet `index` of `count` circling it with a small hop.
function LeashMath.orbitOffset(t: number, index: number, count: number, bodySize: Vector3): Vector3
	local radius = math.max(bodySize.X, bodySize.Z) / 2 + ORBIT_PADDING
	local angle = t * ORBIT_SPEED + (index - 1) * math.pi * 2 / count
	local hop = math.abs(math.sin(t * HOP_SPEED + index))
	return Vector3.new(
		math.cos(angle) * radius,
		-bodySize.Y / 2 + 1 + hop,
		math.sin(angle) * radius
	)
end

-- True while the owner stands near their own blob. `wasHome` widens the limit so the pets do not
-- flip between orbit and follow at the edge.
function LeashMath.shouldOrbit(
	rootPos: Vector3,
	bodyPos: Vector3,
	bodyRadius: number,
	nearStuds: number,
	wasHome: boolean,
	hysteresis: number
): boolean
	local gap = Vector3.new(rootPos.X - bodyPos.X, 0, rootPos.Z - bodyPos.Z).Magnitude - bodyRadius
	return gap <= nearStuds + (if wasHome then hysteresis else 0)
end

-- Teleport or respawn: jump straight to the target instead of gliding across the map.
function LeashMath.shouldSnap(distance: number, snapDistance: number): boolean
	return distance > snapDistance
end

-- Other players' pets this far from the camera drop the leash and effects.
function LeashMath.isFar(distance: number, maxVisibleStuds: number): boolean
	return distance > maxVisibleStuds
end

-- Far pets only update `hz` times a second; hz <= 0 means every frame.
function LeashMath.rateDue(accumulated: number, hz: number): boolean
	return hz <= 0 or accumulated >= 1 / hz
end

return table.freeze(LeashMath)
