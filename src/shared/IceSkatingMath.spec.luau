--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["IceSkatingMath.spec"])()

local IceSkatingMath = require(script.Parent.IceSkatingMath)

local CFG: IceSkatingMath.GlideCfg = {
	MaxSpeed = 26,
	Acceleration = 2.4,
	Drag = 0.85,
	StopSpeed = 0.08,
}

local SOUND_CFG: IceSkatingMath.SoundCfg = {
	MaxSpeed = 26,
	EffectMinSpeed = 2,
	GlideSoundVolume = 0.38,
	GlideSoundPitchMin = 0.65,
	GlideSoundPitchMax = 1.05,
}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

return function()
	-- Moves toward target when input is given and converges without overshooting.
	local target = Vector3.new(CFG.MaxSpeed, 0, 0)
	local v = Vector3.zero
	for _ = 1, 10 do
		local prevDist = (target - v).Magnitude
		v = IceSkatingMath.stepVelocity(v, Vector3.xAxis, 0.1, CFG)
		assert(v.X > 0 and near(v.Y, 0) and near(v.Z, 0), "should accelerate along +X")
		assert((target - v).Magnitude < prevDist, "should move closer to target each step")
	end

	-- Turning carries momentum instead of snapping straight to the new heading.
	local turned = IceSkatingMath.stepVelocity(Vector3.new(20, 0, 0), Vector3.zAxis, 0.1, CFG)
	assert(turned.X > 10 and turned.Z > 0, "turn should preserve forward glide momentum")

	-- Speed is always capped at MaxSpeed (from over-speed start or huge dt).
	local cappedStart = IceSkatingMath.stepVelocity(Vector3.new(90, 5, 0), Vector3.xAxis, 0.1, CFG)
	assert(cappedStart.Magnitude <= CFG.MaxSpeed + 1e-5, "over-speed velocity not capped")
	assert(near(cappedStart.Y, 0), "Y component should stay stripped")
	local cappedHugeDt = IceSkatingMath.stepVelocity(Vector3.zero, Vector3.new(3, 0, 4), 100, CFG)
	assert(near(cappedHugeDt.Magnitude, CFG.MaxSpeed), "huge dt should cap at MaxSpeed")

	-- Analog half-tilt targets half of MaxSpeed instead of full speed.
	local halfStep = IceSkatingMath.stepVelocity(Vector3.zero, Vector3.new(0.5, 0, 0), 0.1, CFG)
	local fullStep = IceSkatingMath.stepVelocity(Vector3.zero, Vector3.xAxis, 0.1, CFG)
	assert(halfStep.X > 0 and halfStep.X < fullStep.X, "half tilt should accelerate slower")
	local halfCap = IceSkatingMath.stepVelocity(Vector3.zero, Vector3.new(0.5, 0, 0), 100, CFG)
	assert(
		near(halfCap.X, CFG.MaxSpeed * 0.5) and near(halfCap.Z, 0),
		"half tilt should converge to half MaxSpeed"
	)

	-- Wall-block release drops stored glide velocity to real XZ velocity when blocked,
	-- ignores vertical speed, and leaves free gliding untouched.
	local free = IceSkatingMath.releaseBlocked(Vector3.new(20, 0, 0), Vector3.new(18, -5, 0), 0.5)
	assert(near(free.X, 20) and near(free.Y, 0) and near(free.Z, 0), "free glide should hold")
	local blocked = IceSkatingMath.releaseBlocked(Vector3.new(20, 0, 0), Vector3.new(2, 25, 3), 0.5)
	assert(
		near(blocked.X, 2) and near(blocked.Y, 0) and near(blocked.Z, 3),
		"blocked glide should drop to real XZ velocity"
	)
	local atRest = IceSkatingMath.releaseBlocked(Vector3.zero, Vector3.zero, 0.5)
	assert(atRest == Vector3.zero, "zero velocity should stay zero")

	-- Drag decays speed when coasting with no input, eventually stopping at zero.
	local coast = Vector3.new(20, 0, 0)
	for _ = 1, 5 do
		local nextCoast = IceSkatingMath.stepVelocity(coast, Vector3.zero, 0.25, CFG)
		assert(nextCoast.Magnitude < coast.Magnitude, "drag did not decay speed")
		coast = nextCoast
	end
	local stopped = IceSkatingMath.stepVelocity(Vector3.new(0.05, 0, 0), Vector3.zero, 0.1, CFG)
	assert(stopped == Vector3.zero, "tiny drift should snap to zero")

	-- Lake bounds cover main circle, attached lobe, and reject outside points.
	local center, r, lobe = Vector3.new(-214, 0, -88), 26, Vector3.new(0.55, 0, 0.35)
	assert(IceSkatingMath.isOnLake(center, center, r, lobe, 0.6), "lake center should be on lake")
	local lobePoint = center + Vector3.new(r * 0.55 + 10, 0, r * 0.35)
	assert(IceSkatingMath.isOnLake(lobePoint, center, r, lobe, 0.6), "lobe should be on lake")
	assert(
		not IceSkatingMath.isOnLake(center + Vector3.new(-r - 5, 0, 0), center, r, lobe, 0.6),
		"shore outside lake should not count"
	)

	-- Sound levels stay silent below threshold and rise with speed up to max volume.
	local quietVol, quietPitch = IceSkatingMath.soundLevels(1, SOUND_CFG)
	assert(quietVol == 0 and near(quietPitch, SOUND_CFG.GlideSoundPitchMin), "should be silent")
	local midVol, midPitch = IceSkatingMath.soundLevels(14, SOUND_CFG)
	local maxVol, maxPitch = IceSkatingMath.soundLevels(50, SOUND_CFG)
	assert(midVol > 0 and midVol < maxVol, "volume should scale with speed")
	assert(near(maxVol, SOUND_CFG.GlideSoundVolume), "volume should clamp at max")
	assert(midPitch > quietPitch and near(maxPitch, SOUND_CFG.GlideSoundPitchMax), "pitch wrong")
end
