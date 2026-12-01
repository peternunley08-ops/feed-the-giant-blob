--!strict
-- Pure math for SnowTrails (issue #223): alternating left/right stride tracking, ground-aligned
-- footprint placement, lake/pond ice exclusion, and fade-out curve.

local Config = require(script.Parent.Config)

local LAKE = Config.Season.Scenes.Lake
local VILLAGE = Config.Season.Village

export type IceDisc = { center: Vector3, radius: number }

local SnowTrailsMath = {}

local EPSILON = 1e-4

local ICE_DISCS: { IceDisc } = table.freeze({
	-- Frozen skating lake main circle (WinterScenes.buildLake).
	table.freeze({ center = LAKE.Center, radius = LAKE.Radius }),
	-- Frozen skating lake second lobe: offset (0.55r, 0, 0.35r), width 1.2r (radius 0.6r).
	table.freeze({
		center = LAKE.Center + LAKE.LobeOffset * LAKE.Radius,
		radius = LAKE.Radius * LAKE.LobeRadiusScale,
	}),
	-- Blobmas Village plaza pond (ChristmasVillage.build).
	table.freeze({
		center = VILLAGE.Center + VILLAGE.PondOffset,
		radius = VILLAGE.PondRadius,
	}),
})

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

-- Flat XZ circle check.
function SnowTrailsMath.inCircle(pos: Vector3, center: Vector3, radius: number): boolean
	local dx, dz = pos.X - center.X, pos.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

-- Flat XZ check against every frozen ice disc (lake main circle, lake second lobe, and village
-- plaza pond). Accepts an optional disc list for testing; defaults to the Config ice discs.
function SnowTrailsMath.isOnIce(pos: Vector3, discs: { IceDisc }?): boolean
	for _, disc in discs or ICE_DISCS do
		if SnowTrailsMath.inCircle(pos, disc.center, disc.radius) then
			return true
		end
	end
	return false
end

return table.freeze(SnowTrailsMath)
