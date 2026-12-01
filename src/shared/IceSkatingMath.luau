--!strict
-- Pure math for lake ice skating (issue #221): horizontal glide velocity easing with gentle
-- drag, lake-ice bounds (main circle + WinterScenes' lobe), skate sound scaling and shack spot.

export type GlideCfg = {
	MaxSpeed: number,
	Acceleration: number,
	Drag: number,
	StopSpeed: number,
}

export type SoundCfg = {
	MaxSpeed: number,
	EffectMinSpeed: number,
	GlideSoundVolume: number,
	GlideSoundPitchMin: number,
	GlideSoundPitchMax: number,
}

local EPSILON = 1e-4

local IceSkatingMath = {}

-- Advances horizontal glide velocity (XZ only). With movement input, eases slowly toward
-- moveDir * MaxSpeed so turns carve wide. Without input, coasts with gentle exponential drag.
function IceSkatingMath.stepVelocity(
	current: Vector3,
	moveDir: Vector3,
	dt: number,
	cfg: GlideCfg
): Vector3
	local vel = Vector3.new(current.X, 0, current.Z)
	if dt > 0 then
		local flatDir = Vector3.new(moveDir.X, 0, moveDir.Z)
		if flatDir.Magnitude > EPSILON then
			local target = flatDir.Unit * cfg.MaxSpeed
			local alpha = 1 - math.exp(-cfg.Acceleration * dt)
			vel = vel:Lerp(target, alpha)
		else
			vel = vel * math.exp(-cfg.Drag * dt)
			if vel.Magnitude < cfg.StopSpeed then
				return Vector3.zero
			end
		end
	end
	local speed = vel.Magnitude
	if speed > cfg.MaxSpeed then
		vel = vel * (cfg.MaxSpeed / speed)
	end
	return vel
end

-- True when `pos` (XZ) lies inside the lake's main circle or its attached lobe.
function IceSkatingMath.isOnLake(
	pos: Vector3,
	center: Vector3,
	radius: number,
	lobeOffset: Vector2,
	lobeRadiusScale: number
): boolean
	local dx, dz = pos.X - center.X, pos.Z - center.Z
	if dx * dx + dz * dz <= radius * radius then
		return true
	end
	local lx = dx - radius * lobeOffset.X
	local lz = dz - radius * lobeOffset.Y
	local lr = radius * lobeRadiusScale
	return lx * lx + lz * lz <= lr * lr
end

-- Returns (volume, playbackSpeed) for the looped ice-glide sound at horizontal `speed`.
function IceSkatingMath.soundLevels(speed: number, cfg: SoundCfg): (number, number)
	if speed < cfg.EffectMinSpeed then
		return 0, cfg.GlideSoundPitchMin
	end
	local span = math.max(cfg.MaxSpeed - cfg.EffectMinSpeed, EPSILON)
	local t = math.clamp((speed - cfg.EffectMinSpeed) / span, 0, 1)
	local volume = cfg.GlideSoundVolume * t
	local pitch = cfg.GlideSoundPitchMin + (cfg.GlideSoundPitchMax - cfg.GlideSoundPitchMin) * t
	return volume, pitch
end

-- Places the rental shack `shoreOffset` studs past the lake edge at `angleDeg`, facing center.
function IceSkatingMath.shackCFrame(
	center: Vector3,
	radius: number,
	angleDeg: number,
	shoreOffset: number
): CFrame
	local a = math.rad(angleDeg)
	local spot = center + Vector3.new(math.cos(a), 0, math.sin(a)) * (radius + shoreOffset)
	return CFrame.lookAt(spot, center)
end

return table.freeze(IceSkatingMath)
