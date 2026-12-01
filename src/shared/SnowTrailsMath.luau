--!strict
-- Pure math for SnowTrails (issue #223): alternating left/right stride tracking, ground-aligned
-- footprint placement, lake-ice exclusion, and fade-out curve.

local SnowTrailsMath = {}

local EPSILON = 1e-4

-- Alternates left (-1) and right (+1) footsteps.
function SnowTrailsMath.nextSide(side: number): number
	return if side < 0 then 1 else -1
end

-- Advances horizontal travel toward the next stride. Returns (shouldStamp, nextCarry, nextSide).
-- A teleport-sized jump resets carry to 0 so it stamps at most one print.
function SnowTrailsMath.advanceStride(
	carry: number,
	delta: Vector3,
	stride: number,
	side: number
): (boolean, number, number)
	local total = carry + Vector3.new(delta.X, 0, delta.Z).Magnitude
	if stride <= 0 or total < stride then
		return false, total, side
	end
	local rem = total - stride
	if rem >= stride then
		rem = 0
	end
	return true, rem, SnowTrailsMath.nextSide(side)
end

-- Places a footprint on the ground plane aligned to `normal` (up) and `moveDir` (forward),
-- offset laterally by `side * sideOffset` and lifted along `normal` by `lift`.
function SnowTrailsMath.footprintCFrame(
	hitPos: Vector3,
	normal: Vector3,
	moveDir: Vector3,
	side: number,
	sideOffset: number,
	lift: number
): CFrame
	local up = if normal.Magnitude > EPSILON then normal.Unit else Vector3.yAxis
	local proj = moveDir - up * moveDir:Dot(up)
	if proj.Magnitude <= EPSILON then
		local fallback = if math.abs(up.Y) < 0.99 then Vector3.yAxis else Vector3.zAxis
		proj = fallback - up * fallback:Dot(up)
	end
	local forward = proj.Unit
	local right = forward:Cross(up).Unit
	local pos = hitPos + right * (side * sideOffset) + up * lift
	return CFrame.fromMatrix(pos, right, up)
end

-- Transparency curve: starts at `baseTransparency` at age 0, holds briefly then eases to 1.
function SnowTrailsMath.fadeTransparency(
	age: number,
	duration: number,
	baseTransparency: number
): number
	if duration <= 0 then
		return 1
	end
	local t = math.clamp(age / duration, 0, 1)
	return baseTransparency + (1 - baseTransparency) * (t * t)
end

-- Flat XZ circle check (used to keep snow prints off the frozen skating lake).
function SnowTrailsMath.inCircle(pos: Vector3, center: Vector3, radius: number): boolean
	local dx, dz = pos.X - center.X, pos.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

return table.freeze(SnowTrailsMath)
