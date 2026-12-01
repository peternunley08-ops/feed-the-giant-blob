--!strict
-- Village bell tower (issue #237). Client-only and cosmetic: a stone tower with a clock face on
-- each side, a swinging bell and a snowy roof. The hands follow Lighting.ClockTime, which
-- WinterSky sets from server time, so every player sees the same time. On each in-game hour the
-- bell rings that many chimes (12-hour style), swings, and shakes a puff of snow off the roof.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BellTowerMath = require(ReplicatedStorage.Shared.BellTowerMath)
local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local CFG = Config.Season.BellTower
local Block, Ball, Cylinder = BlobmasParts.Block, BlobmasParts.Ball, BlobmasParts.Cylinder
local SNOW, GOLD = BlobmasParts.SNOW, BlobmasParts.GOLD
local STONE = Color3.fromRGB(176, 170, 162)
local STONE_DARK = Color3.fromRGB(128, 122, 118)
local TIMBER = Color3.fromRGB(120, 82, 52)
local ROOF_RED = Color3.fromRGB(150, 60, 55)
local BRASS = Color3.fromRGB(225, 175, 70)
local FACE = Color3.fromRGB(244, 232, 198)
local HAND_INK = Color3.fromRGB(22, 20, 26)
local COBBLE, BRICK = Enum.Material.Cobblestone, Enum.Material.Brick
local WOOD, PLANKS, METAL = Enum.Material.Wood, Enum.Material.WoodPlanks, Enum.Material.Metal
local v3, cf = Vector3.new, CFrame.new

-- Structural dimensions (studs).
local WIDTH, SHAFT_H, FACE_Y, FACE_SIZE = 7, 24, 17, 5.4
local BELFRY_Y, POST_H, BEAM_Y = 25, 6, 30.4
local HOUR_LEN, MINUTE_LEN = 1.3, 2.0
local SWING_SETTLED = 5 -- settle times after which the swing is too small to see
local OUTWARD = { v3(0, 0, 1), v3(1, 0, 0), v3(0, 0, -1), v3(-1, 0, 0) }

type Hand = { part: Part, face: CFrame, length: number, z: number, isHour: boolean }
type BellPart = { part: Part, rel: CFrame }

local BellTower = {}

-- True inside the tower's yard, so the decor fill never drops a prop on it.
function BellTower.covers(p: Vector3): boolean
	return Vector3.new(p.X - CFG.Center.X, 0, p.Z - CFG.Center.Z).Magnitude < CFG.SkipRadius
end

local function makeSnowPuff(parent: Part): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Color, pe.Rate, pe.Lifetime = ColorSequence.new(SNOW), 0, NumberRange.new(0.9, 1.5)
	pe.Speed, pe.SpreadAngle = NumberRange.new(3, 7), Vector2.new(180, 60)
	pe.Acceleration, pe.LightInfluence = v3(0, -9, 0), 0.6
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Parent = parent
	return pe
end

-- One clock face on a wall: brass rim, matte cream plate (no neon bloom), marks, hands and soft dial lamp.
local function buildFace(B: BlobmasParts.Builder, face: CFrame, hands: { Hand })
	local lie = CFrame.Angles(0, math.rad(90), 0) -- cylinders lie along X, so turn them to the wall
	B.part(Cylinder, v3(0.3, FACE_SIZE + 0.9, FACE_SIZE + 0.9), face * lie, BRASS, METAL)
	B.part(
		Cylinder,
		v3(0.3, FACE_SIZE, FACE_SIZE),
		face * cf(0, 0, 0.12) * lie,
		FACE,
		Enum.Material.SmoothPlastic
	)
	for i = 0, 3 do -- marks at 12, 3, 6 and 9
		local mark = face
			* CFrame.Angles(0, 0, math.rad(i * 90))
			* cf(0, FACE_SIZE / 2 - 0.45, 0.32)
		B.part(Block, v3(0.34, 0.72, 0.16), mark, HAND_INK)
	end
	for _, isHour in { true, false } do
		local length = if isHour then HOUR_LEN else MINUTE_LEN
		local part = B.part(Block, v3(if isHour then 0.46 else 0.32, length, 0.16), face, HAND_INK)
		table.insert(hands, {
			part = part,
			face = face,
			length = length,
			z = if isHour then 0.36 else 0.48,
			isHour = isHour,
		})
	end
	local pin = B.part(Ball, v3(0.55, 0.55, 0.55), face * cf(0, 0, 0.52), BRASS, METAL)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows = FACE, 0.75, 8, false
	lamp.Parent = pin
end

-- Builds the tower on `base` (ground level; `skirt` studs of foundation reach down).
local function buildTower(folder: Folder, base: CFrame, skirt: number)
	local B = BlobmasParts.makeBuilder(folder)
	local half = WIDTH / 2
	local function at(y: number): CFrame
		return base * cf(0, y, 0)
	end

	-- Solid stone so players and the camera can't pass through (makeBuilder parts default to ghosts).
	B.part(Block, v3(WIDTH + 1.4, 1 + skirt, WIDTH + 1.4), at(0.5 - skirt / 2), STONE_DARK, COBBLE).CanCollide =
		true
	B.part(Block, v3(WIDTH, SHAFT_H, WIDTH), at(1 + SHAFT_H / 2), STONE, BRICK).CanCollide = true
	for _, x in { -half, half } do
		for _, z in { -half, half } do
			B.part(
				Block,
				v3(1, SHAFT_H + 0.4, 1),
				base * cf(x, 1 + SHAFT_H / 2, z),
				STONE_DARK,
				COBBLE
			).CanCollide =
				true
		end
	end

	-- A clock face on every side, so it reads from anywhere in the village.
	local hands: { Hand } = {}
	for _, out in OUTWARD do
		local center = base.Position + v3(0, FACE_Y, 0) + out * (half + 0.1)
		buildFace(B, CFrame.lookAt(center, center - out), hands) -- local +Z points out of the wall
	end

	-- Open belfry: floor, corner posts, low rails and a beam for the bell.
	B.part(Block, v3(WIDTH + 1.4, 0.8, WIDTH + 1.4), at(BELFRY_Y + 0.4), TIMBER, PLANKS)
	for _, x in { -half + 0.5, half - 0.5 } do
		for _, z in { -half + 0.5, half - 0.5 } do
			B.part(
				Block,
				v3(1, POST_H, 1),
				base * cf(x, BELFRY_Y + 0.8 + POST_H / 2, z),
				TIMBER,
				WOOD
			)
		end
	end
	for _, out in OUTWARD do
		local rail = CFrame.lookAt(base.Position + out * (half - 0.5), base.Position)
		B.part(Block, v3(WIDTH - 1, 1, 0.4), rail * cf(0, BELFRY_Y + 1.8, 0), TIMBER, WOOD)
	end
	local beam = B.part(Block, v3(WIDTH - 1, 0.6, 0.6), at(BEAM_Y), TIMBER, WOOD)

	-- Stepped snowy roof with a gold finial; the snow puffs fly off the lowest layer.
	local roofY = BELFRY_Y + 0.8 + POST_H
	local eaves: Part? = nil
	for layer = 1, 4 do
		local w = WIDTH + 3 - (layer - 1) * 2.4
		local y = roofY + (layer - 0.5) * 1.1
		local part = B.part(Block, v3(w, 1.1, w), at(y), ROOF_RED, WOOD)
		B.part(Block, v3(w - 0.4, 0.3, w - 0.4), at(y + 0.6), SNOW, Enum.Material.Snow)
		eaves = eaves or part
	end
	B.part(Ball, v3(1.3, 1.3, 1.3), at(roofY + 5), GOLD, METAL)

	-- The bell hangs from the beam; each part is posed relative to the pivot on every swing.
	local pivot = at(BEAM_Y - 0.3)
	local bell: { BellPart } = {}
	for _, spec in
		{
			{ Ball, v3(2.8, 3, 2.8), cf(0, -1.9, 0), BRASS },
			{
				Cylinder,
				v3(0.5, 3.4, 3.4),
				cf(0, -3.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
				BRASS,
			},
			{ Ball, v3(0.8, 0.8, 0.8), cf(0, -3.7, 0), STONE_DARK },
		} :: { { any } }
	do
		local rel = spec[3] :: CFrame
		table.insert(
			bell,
			{ part = B.part(spec[1], spec[2], pivot * rel, spec[4], METAL), rel = rel }
		)
	end
	return hands, bell, pivot, beam, makeSnowPuff(assert(eaves, "roof layer"))
end

local function placeHand(hand: Hand, degrees: number)
	hand.part.CFrame = hand.face
		* CFrame.Angles(0, 0, -math.rad(degrees))
		* cf(0, hand.length / 2, hand.z)
end

-- `ground` is the map's ground part; with Terrain it is all the tower may stand on.
function BellTower.build(decorFolder: Folder, ground: Instance?)
	local folder = Instance.new("Folder")
	folder.Name = "BellTower"
	folder.Parent = decorFolder

	local surfaces: { Instance } = { workspace.Terrain }
	if ground then
		table.insert(surfaces, ground)
	end
	local points = { CFG.Center }
	for _, x in { -WIDTH / 2, WIDTH / 2 } do
		for _, z in { -WIDTH / 2, WIDTH / 2 } do
			table.insert(points, CFG.Center + v3(x, 0, z))
		end
	end
	local baseY, skirt = GroundSnap.fit(GroundSnap.sample(points, surfaces))
	local base = cf(CFG.Center.X, baseY, CFG.Center.Z)
	local hands, bell, pivot, beam, snowPuff = buildTower(folder, base, skirt)

	local voices: { Sound } = {}
	for _ = 1, CFG.ChimeVoices do
		local s = Instance.new("Sound")
		s.SoundId, s.Volume = "rbxassetid://" .. CFG.BellSoundId, CFG.BellVolume
		s.PlaybackSpeed, s.RollOffMode = CFG.BellBaseSpeed, Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance, s.RollOffMaxDistance = CFG.BellRollOff.Min, CFG.BellRollOff.Max
		s.Parent = beam
		table.insert(voices, s)
	end

	local function swingBell(degrees: number)
		local tilt = CFrame.Angles(math.rad(degrees), 0, 0)
		for _, b in bell do
			b.part.CFrame = pivot * tilt * b.rel
		end
	end

	local center = base.Position + v3(0, BELFRY_Y, 0)
	local clock, handClock, lastRing = 0, math.huge, -math.huge
	-- nil until the first frame: WinterSky sets ClockTime on its first Heartbeat, so reading it
	-- at build time could compare the place default against real sky time and ring on join.
	local prevClockTime: number? = nil
	local queued, nextChime, voice = 0, 0, 1
	local swingStart, swinging, grouped = -math.huge, false, false
	local connection = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		local clockTime = Lighting.ClockTime
		local struck = if prevClockTime
			then BellTowerMath.struckHour(prevClockTime, clockTime)
			else nil
		prevClockTime = clockTime
		if not grouped then
			local group = SoundFx.SfxGroup()
			if group then
				for _, s in voices do
					s.SoundGroup = group
				end
				grouped = true
			end
		end
		local camera = workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - center).Magnitude > CFG.CullDistance then
			queued, handClock = 0, math.huge -- far away: nothing rings, and the hands catch up on return
			return
		end
		-- Sky blends sweep many hours in seconds, so ring at most one full sequence per gap.
		if
			struck
			and queued == 0
			and BellTowerMath.canRing(clock, lastRing, CFG.RingGapSeconds)
		then
			queued, nextChime, lastRing = BellTowerMath.chimeCount(struck), clock, clock
		end
		if queued > 0 and clock >= nextChime then
			queued -= 1
			nextChime = clock + CFG.ChimeInterval
			local sound = voices[voice]
			voice = voice % #voices + 1
			sound.TimePosition = 0
			sound:Play()
			snowPuff:Emit(CFG.SnowPuffCount)
			swingStart = clock
		end
		local elapsed = clock - swingStart
		if elapsed < CFG.SwaySettleSeconds * SWING_SETTLED then
			swinging = true
			swingBell(
				BellTowerMath.swing(elapsed, CFG.SwayDegrees, CFG.SwayHz, CFG.SwaySettleSeconds)
			)
		elseif swinging then
			swinging = false
			swingBell(0)
		end
		handClock += dt
		if handClock >= 1 / CFG.HandHz then
			handClock = 0
			local hourDeg, minuteDeg = BellTowerMath.handAngles(clockTime)
			for _, hand in hands do
				placeHand(hand, if hand.isHour then hourDeg else minuteDeg)
			end
		end
	end)
	folder.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

return BellTower
