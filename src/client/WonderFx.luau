--!strict
-- Blobmas village magic (issue #217): snow-globe orbs over the lake and plaza, musical
-- ornaments around the market tree, and a server-synced night sleigh parade. Cosmetic only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ViewMath = require(ReplicatedStorage.Shared.ViewMath)
local WonderMath = require(ReplicatedStorage.Shared.WonderMath)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local W, SKY, SCENES = Config.Season.Wonder, Config.Season.Sky, Config.Season.Scenes
local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT = BlobmasParts.UPRIGHT
local WHITE, RED, GOLD, PINE, COAL =
	BlobmasParts.WHITE, BlobmasParts.RED, BlobmasParts.GOLD, BlobmasParts.PINE, BlobmasParts.COAL

local COOL_SHADOW = Color3.fromRGB(28, 42, 82)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local ORB_GLASS_TINT = COOL_SHADOW:Lerp(WHITE, 0.8)
local ORB_SHELL_TINT = COOL_SHADOW:Lerp(WHITE, 0.62)
local REINDEER_COAT = Color3.fromRGB(215, 170, 110)

type RigPart = { part: Part, offset: CFrame }
type Voice = { att: Attachment, sound: Sound }
type Orb = {
	path: WonderMath.OrbPath,
	glass: Part,
	shell: Part,
	starA: Part,
	starB: Part,
	light: PointLight,
	snow: ParticleEmitter,
	sparkle: ParticleEmitter,
	cooldownUntil: number,
	pulseEnd: number,
	pulsing: boolean,
	active: boolean,
}
type Ornament = {
	index: number,
	noteSpeed: number,
	parts: { RigPart },
	sparkle: ParticleEmitter,
	cooldownUntil: number,
	wobbleEnd: number,
}
type ReindeerRig = { offset: CFrame, phase: number, parts: { RigPart } }

local WonderFx = {}

local function makeSparkle(parent: Instance, size: number): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Color, pe.LightEmission, pe.Rate = ColorSequence.new(WARM_GLOW, WHITE), 1, 0
	pe.Lifetime, pe.Speed = NumberRange.new(0.45, 0.85), NumberRange.new(5, 11)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Parent = parent
	return pe
end

local function makeChimePool(B: BlobmasParts.Builder, allSounds: { Sound }): (Vector3, number) -> ()
	local anchor = B.part(Block, Vector3.one, CFrame.identity, WHITE)
	anchor.Name, anchor.Transparency = "ChimeAnchor", 1
	local voices: { Voice } = {}
	for i = 1, W.MaxChimeVoices do
		local att = Instance.new("Attachment")
		att.Name, att.Parent = "Chime" .. i, anchor
		local s = Instance.new("Sound")
		s.SoundId, s.Volume = "rbxassetid://" .. W.BellSoundId, W.BellVolume
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance, s.RollOffMaxDistance = W.BellRollOff.Min, W.BellRollOff.Max
		s.Parent = att
		table.insert(voices, { att = att, sound = s })
		table.insert(allSounds, s)
	end
	local nextVoice = 1
	return function(pos: Vector3, pitch: number)
		local voice: Voice? = nil
		for _, v in voices do
			if not v.sound.IsPlaying then
				voice = v
				break
			end
		end
		local pick = voice or voices[nextVoice]
		if not voice then
			nextVoice = nextVoice % #voices + 1
		end
		pick.att.WorldPosition = pos
		pick.sound.PlaybackSpeed, pick.sound.TimePosition = pitch, 0
		pick.sound:Play()
	end
end

local function buildOrbs(B: BlobmasParts.Builder): { Orb }
	local orbs: { Orb } = {}
	local lakeCount = math.floor(W.OrbCount / 2)
	local plazaCount = math.max(W.OrbCount - lakeCount, 1)
	local d = W.OrbRadius * 2
	for i = 1, W.OrbCount do
		local center, radius
		if i <= lakeCount then
			center, radius = SCENES.Lake.Center, W.OrbLakeRadius
		else
			local a = (i - lakeCount - 1) / plazaCount * 2 * math.pi + 0.5
			center = Vector3.new(math.cos(a) * W.OrbPlazaRing, 0, math.sin(a) * W.OrbPlazaRing)
			radius = Vector2.new(W.OrbPlazaDrift, W.OrbPlazaDrift)
		end
		local path: WonderMath.OrbPath = {
			center = center,
			radius = radius,
			freq = W.OrbPathFreqs[(i - 1) % #W.OrbPathFreqs + 1],
			phase = i * 1.37,
		}
		local cf = CFrame.new(WonderMath.orbPosition(path, W.OrbHeight, 0))
		local glass = B.part(Ball, Vector3.one * d, cf, ORB_GLASS_TINT, Enum.Material.Glass)
		glass.Transparency = W.OrbGlassTransparency
		local shell = B.part(
			Ball,
			Vector3.one * (d * W.OrbInnerScale),
			cf,
			ORB_SHELL_TINT,
			Enum.Material.ForceField
		)
		shell.Transparency = W.OrbShellTransparency
		local starSize = Vector3.new(0.8, 0.8, 0.22)
		local starA = B.part(Block, starSize, cf, WARM_GLOW, Enum.Material.Neon)
		local starB = B.part(
			Block,
			starSize,
			cf * CFrame.Angles(0, 0, math.rad(45)),
			WARM_GLOW,
			Enum.Material.Neon
		)
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range =
			WARM_GLOW, W.OrbLightBrightness.Min, W.OrbLightRange
		light.Parent = starA
		local snow = Instance.new("ParticleEmitter")
		snow.Color, snow.LightEmission, snow.LockedToPart = ColorSequence.new(WHITE), 0.4, true
		snow.Rate, snow.Lifetime, snow.Speed =
			W.OrbSnowRate, NumberRange.new(1.1, 1.9), NumberRange.new(0.3, 0.9)
		snow.EmissionDirection, snow.Size, snow.Parent =
			Enum.NormalId.Bottom, NumberSequence.new(0.14, 0.04), glass
		table.insert(orbs, {
			path = path,
			glass = glass,
			shell = shell,
			starA = starA,
			starB = starB,
			light = light,
			snow = snow,
			sparkle = makeSparkle(glass, 0.45),
			cooldownUntil = 0,
			pulseEnd = 0,
			pulsing = false,
			active = true,
		})
	end
	return orbs
end

local function buildOrnaments(B: BlobmasParts.Builder, treeCenter: Vector3): { Ornament }
	local ornaments: { Ornament } = {}
	local boxColors = { RED, GOLD, PINE }
	for i = 1, W.OrnamentCount do
		local off, spin = WonderMath.ornamentOffset(i, W, 0)
		local initCf = CFrame.new(treeCenter + off) * CFrame.Angles(0, spin, 0)
		local parts: { RigPart } = {}
		local function add(p: Part, offset: CFrame, gloss: number)
			p.Reflectance, p.CFrame = gloss, initCf * offset
			table.insert(parts, { part = p, offset = offset })
		end
		local style = (i - 1) % 4 + 1
		if style <= 2 then
			local main, cap = if style == 1 then RED else GOLD, if style == 1 then GOLD else RED
			add(B.part(Ball, Vector3.one * 2.1, initCf, main), CFrame.identity, 0.35)
			add(
				B.part(Cylinder, Vector3.new(0.45, 0.7, 0.7), initCf, cap),
				CFrame.new(0, 1.15, 0) * UPRIGHT,
				0.3
			)
		elseif style == 3 then
			add(B.part(Ball, Vector3.one * 2.1, initCf, WHITE), CFrame.identity, 0.3)
			for _, tilt in { 35, -35 } do
				add(
					B.part(Cylinder, Vector3.new(0.24, 2.18, 2.18), initCf, RED),
					CFrame.Angles(math.rad(tilt), 0, math.rad(90)),
					0.3
				)
			end
		else
			local box = boxColors[(i - 1) % #boxColors + 1]
			local ribbon = if box == GOLD then RED else GOLD
			add(B.part(Block, Vector3.new(2, 1.9, 2), initCf, box), CFrame.identity, 0.25)
			add(B.part(Block, Vector3.new(2.12, 2.02, 0.36), initCf, ribbon), CFrame.identity, 0.3)
			add(B.part(Block, Vector3.new(0.36, 2.02, 2.12), initCf, ribbon), CFrame.identity, 0.3)
		end
		table.insert(ornaments, {
			index = i,
			noteSpeed = WonderMath.pentatonicSpeed(i, W.PentatonicSemitones, W.BellBaseSpeed),
			parts = parts,
			sparkle = makeSparkle(parts[1].part, 0.38),
			cooldownUntil = 0,
			wobbleEnd = 0,
		})
	end
	return ornaments
end

local function buildParade(
	B: BlobmasParts.Builder,
	allSounds: { Sound }
): (
	{ RigPart },
	{ ReindeerRig },
	Trail,
	ParticleEmitter,
	PointLight,
	Sound
)
	local parkCf = CFrame.new(W.ParadeStart)
	local sleigh: { RigPart } = {}
	local function addS(
		shape: Enum.PartType,
		size: Vector3,
		off: CFrame,
		col: Color3,
		mat: Enum.Material?
	): Part
		local p = B.part(shape, size, parkCf * off, col, mat)
		p.Transparency = 1
		table.insert(sleigh, { part = p, offset = off })
		return p
	end

	local rows = math.max(1, math.ceil(W.ParadeReindeerCount / 2))
	local leadZ = -12 - (rows - 1) * 9
	local reinLen, reinMidZ = math.abs(leadZ) - 4, (-4 + leadZ) * 0.5
	-- Sleigh faces local -Z (CFrame.lookAt forward): red body, gold runners, Neon trim.
	local body = addS(Block, Vector3.new(4.6, 0.7, 8), CFrame.identity, RED)
	addS(Block, Vector3.new(4.6, 3, 0.7), CFrame.new(0, 1.7, 3.7), RED)
	addS(
		Block,
		Vector3.new(4.6, 2.2, 0.7),
		CFrame.new(0, 1.3, -3.7) * CFrame.Angles(math.rad(-18), 0, 0),
		RED
	)
	for _, s in { -1, 1 } do
		addS(Block, Vector3.new(0.6, 2, 7.6), CFrame.new(s * 2.1, 1.2, 0), RED)
		addS(Block, Vector3.new(0.45, 0.45, 10.2), CFrame.new(s * 2.2, -1.3, -0.3), GOLD)
		addS(
			Block,
			Vector3.new(0.45, 0.45, 2.4),
			CFrame.new(s * 2.2, -0.5, -5.8) * CFrame.Angles(math.rad(42), 0, 0),
			GOLD
		)
		addS(Block, Vector3.new(0.35, 1.1, 0.45), CFrame.new(s * 2.2, -0.65, 2.1), GOLD)
		addS(Block, Vector3.new(0.35, 1.1, 0.45), CFrame.new(s * 2.2, -0.65, -2.3), GOLD)
		addS(
			Block,
			Vector3.new(0.25, 0.25, 7.8),
			CFrame.new(s * 2.15, 2.3, 0),
			WARM_GLOW,
			Enum.Material.Neon
		)
		addS(
			Block,
			Vector3.new(0.14, 0.14, reinLen),
			CFrame.new(s * 2.3, 0.9, reinMidZ),
			WARM_GLOW,
			Enum.Material.Neon
		)
	end
	local lantern =
		addS(Ball, Vector3.one * 1.1, CFrame.new(0, 2.5, -4.1), WARM_GLOW, Enum.Material.Neon)
	addS(Block, Vector3.new(1.8, 1.6, 1.8), CFrame.new(-0.7, 1.1, 1.4), GOLD)
	addS(Block, Vector3.new(1.5, 1.3, 1.5), CFrame.new(0.9, 1, 1.7), PINE)

	local lanternLight = Instance.new("PointLight")
	lanternLight.Color, lanternLight.Brightness, lanternLight.Range, lanternLight.Enabled =
		WARM_GLOW, 2, 40, false
	lanternLight.Parent = lantern

	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a0.Parent = Vector3.new(-2.2, -1, 4.4), body
	a1.Position, a1.Parent = Vector3.new(2.2, -1, 4.4), body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color, trail.Transparency =
		ColorSequence.new(WARM_GLOW, WHITE), NumberSequence.new(0.25, 1)
	trail.LightEmission, trail.Lifetime, trail.Enabled, trail.Parent = 1, 2.4, false, body

	local stardust = Instance.new("ParticleEmitter")
	stardust.Color, stardust.LightEmission, stardust.Rate =
		ColorSequence.new(WARM_GLOW, WHITE), 1, W.ParadeStardustRate
	stardust.Lifetime, stardust.Speed = NumberRange.new(2, 3.5), NumberRange.new(2, 6)
	stardust.Acceleration, stardust.SpreadAngle = Vector3.new(0, -4, 0), Vector2.new(45, 45)
	stardust.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	stardust.Enabled, stardust.Parent = false, body

	local bell = Instance.new("Sound")
	bell.Name, bell.SoundId = "SleighBells", "rbxassetid://" .. W.SleighBellSoundId
	bell.Volume, bell.PlaybackSpeed, bell.Looped = W.SleighBellVolume, W.SleighBellSpeed, true
	bell.RollOffMode = Enum.RollOffMode.InverseTapered
	bell.RollOffMinDistance, bell.RollOffMaxDistance =
		W.SleighBellRollOff.Min, W.SleighBellRollOff.Max
	bell.Parent = body
	table.insert(allSounds, bell)

	-- Original chunky blocky glowing reindeer (no famous characters, no red noses).
	local reindeer: { ReindeerRig } = {}
	for i = 1, W.ParadeReindeerCount do
		local row, side = math.floor((i - 1) / 2), if i % 2 == 1 then -1 else 1
		local baseOff = CFrame.new(side * 2.8, 0.4, -12 - row * 9)
		local rParts: { RigPart } = {}
		local function addR(size: Vector3, off: CFrame, col: Color3, mat: Enum.Material?)
			local p = B.part(Block, size, parkCf * baseOff * off, col, mat)
			p.Transparency = 1
			table.insert(rParts, { part = p, offset = off })
		end
		addR(Vector3.new(1.8, 2, 4.2), CFrame.identity, REINDEER_COAT)
		addR(Vector3.new(2, 2.2, 0.5), CFrame.new(0, 0.05, -1.4), WARM_GLOW, Enum.Material.Neon)
		addR(Vector3.new(1.4, 1.8, 2), CFrame.new(0, 1.4, -2.1), REINDEER_COAT)
		addR(Vector3.new(0.8, 0.6, 0.5), CFrame.new(0, 1.15, -3.2), COAL)
		addR(Vector3.new(1.4, 1.8, 0.7), CFrame.new(0, -1.7, -1.3), REINDEER_COAT)
		addR(Vector3.new(1.4, 1.8, 0.7), CFrame.new(0, -1.7, 1.3), REINDEER_COAT)
		for _, aSide in { -1, 1 } do
			addR(
				Vector3.new(0.22, 1.5, 0.22),
				CFrame.new(aSide * 0.6, 2.8, -1.9)
					* CFrame.Angles(math.rad(-15), 0, math.rad(aSide * -22)),
				WARM_GLOW,
				Enum.Material.Neon
			)
		end
		table.insert(reindeer, { offset = baseOff, phase = i * 1.4, parts = rParts })
	end
	return sleigh, reindeer, trail, stardust, lanternLight, bell
end

function WonderFx.start(decorFolder: Folder)
	if not Config.Season.Christmas or decorFolder:FindFirstChild("WonderFx") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "WonderFx", decorFolder
	local B = BlobmasParts.makeBuilder(folder)
	local treeCenter =
		WonderMath.marketTreeCenter(SCENES.Market.Center, SCENES.Market.Length, W.MarketTreeOffset)
	local allSounds: { Sound } = {}
	local playChime = makeChimePool(B, allSounds)
	local orbs = buildOrbs(B)
	local ornaments = buildOrnaments(B, treeCenter)
	local sleigh, reindeer, trail, stardust, lanternLight, sleighBell = buildParade(B, allSounds)

	local baseGlass = Vector3.one * (W.OrbRadius * 2)
	local baseShell = baseGlass * W.OrbInnerScale
	local starCross = CFrame.Angles(0, 0, math.rad(45))
	local orbNotes, rng, player = #W.PentatonicSemitones * 2, Random.new(), Players.LocalPlayer
	local grouped, paradeVisible, clock = false, false, 0
	local heldOrnament: number? = nil -- the ornament the body is touching, so neighbors stay quiet
	local gaps: { number } = table.create(#ornaments, math.huge)

	local function setParadeVisible(visible: boolean)
		if visible == paradeVisible then
			return
		end
		paradeVisible = visible
		local tr = if visible then 0 else 1
		for _, rp in sleigh do
			rp.part.Transparency = tr
		end
		for _, r in reindeer do
			for _, rp in r.parts do
				rp.part.Transparency = tr
			end
		end
		lanternLight.Enabled, stardust.Enabled, trail.Enabled = visible, visible, visible
		if visible then
			trail:Clear()
			if grouped and not sleighBell.IsPlaying then
				sleighBell:Play()
			end
		else
			stardust:Clear()
			if sleighBell.IsPlaying then
				sleighBell:Stop()
			end
		end
	end

	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if not grouped then
			local group = SoundFx.SfxGroup()
			if group then
				for _, s in allSounds do
					s.SoundGroup = group
				end
				grouped = true
				if paradeVisible and not sleighBell.IsPlaying then
					sleighBell:Play()
				end
			end
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local camPos, view = cam.CFrame.Position, ViewMath.of(cam)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local rootPos: Vector3? = if root and root:IsA("BasePart") then root.Position else nil
		-- Ornaments chime on real contact with the avatar's box, so neighbors don't both ring.
		local bodyCf, bodySize = CFrame.identity, Vector3.zero
		if rootPos and (treeCenter - rootPos).Magnitude <= W.OrnamentCullDistance then
			bodyCf, bodySize = (player.Character :: Model):GetBoundingBox()
		end

		for _, orb in orbs do
			if (orb.path.center - camPos).Magnitude > W.OrbCullDistance then
				if orb.active then
					orb.active, orb.snow.Enabled, orb.light.Enabled = false, false, false
				end
				continue
			end
			if not orb.active then
				orb.active, orb.snow.Enabled, orb.light.Enabled = true, true, true
			end
			local pos = WonderMath.orbPosition(orb.path, W.OrbHeight, clock)
			-- Everywhere the orb and its light can reach.
			local reach = orb.path.radius.Magnitude + W.OrbHeight.Max + W.OrbLightRange
			if ViewMath.sees(view, orb.path.center, reach) then
				local cf = CFrame.new(pos)
				orb.glass.CFrame, orb.shell.CFrame = cf, cf
				local spinCf = cf * CFrame.Angles(0, clock * W.OrbStarSpinSpeed + orb.path.phase, 0)
				orb.starA.CFrame, orb.starB.CFrame = spinCf, spinCf * starCross
			end
			if
				rootPos
				and clock >= orb.cooldownUntil
				and (rootPos - pos).Magnitude <= W.OrbTriggerRange
			then
				orb.cooldownUntil, orb.pulseEnd, orb.pulsing =
					clock + W.OrbCooldownSeconds, clock + W.OrbPulseSeconds, true
				orb.sparkle:Emit(W.OrbBurstCount)
				if grouped then
					playChime(
						pos,
						WonderMath.pentatonicSpeed(
							rng:NextInteger(1, orbNotes),
							W.PentatonicSemitones,
							W.BellBaseSpeed
						)
					)
				end
			end
			if orb.pulsing then
				local rem = (orb.pulseEnd - clock) / W.OrbPulseSeconds
				if rem <= 0 then
					orb.pulsing = false
					orb.glass.Size, orb.shell.Size = baseGlass, baseShell
					orb.glass.Transparency, orb.light.Brightness =
						W.OrbGlassTransparency, W.OrbLightBrightness.Min
				else
					local p = math.sin(math.pi * rem)
					orb.glass.Size, orb.shell.Size =
						baseGlass * (1 + W.OrbPulseScale * p), baseShell * (1 + W.OrbPulseScale * p)
					orb.glass.Transparency = W.OrbGlassTransparency * (1 - W.OrbPulseClear * p)
					orb.light.Brightness = W.OrbLightBrightness.Min
						+ (W.OrbLightBrightness.Max - W.OrbLightBrightness.Min) * p
				end
			end
		end

		if
			(treeCenter - camPos).Magnitude <= W.OrnamentCullDistance
			and ViewMath.sees(view, treeCenter, W.OrnamentRadius + W.OrnamentHeight.Max)
		then
			for i, orn in ornaments do
				local off, spin = WonderMath.ornamentOffset(orn.index, W, clock)
				local pos, tilt = treeCenter + off, 0
				if clock < orn.wobbleEnd then
					local rem = (orn.wobbleEnd - clock) / W.OrnamentWobbleSeconds
					tilt = math.sin(rem * math.pi * 4) * W.OrnamentWobbleAngle * rem
				end
				local cf = CFrame.new(pos) * CFrame.Angles(tilt, spin, tilt * 0.7)
				for _, rp in orn.parts do
					rp.part.CFrame = cf * rp.offset
				end
				gaps[i] = if rootPos
					then WonderMath.boxDistance(bodyCf:PointToObjectSpace(pos), bodySize)
					else math.huge
			end
			local touched = WonderMath.pickOrnament(gaps, heldOrnament, W.OrnamentTouchRange)
			local orn = if touched and touched ~= heldOrnament then ornaments[touched] else nil
			if orn and clock >= orn.cooldownUntil then
				orn.cooldownUntil, orn.wobbleEnd =
					clock + W.OrnamentCooldownSeconds, clock + W.OrnamentWobbleSeconds
				orn.sparkle:Emit(W.OrnamentBurstCount)
				if grouped then
					playChime(orn.parts[1].part.Position, orn.noteSpeed)
				end
			end
			heldOrnament = touched
		end

		local progress = WonderMath.paradeProgress(
			workspace:GetServerTimeNow() + W.ParadeTimeOffsetSeconds,
			W,
			SKY
		)
		if progress then
			local pos, fwd =
				WonderMath.paradeArcPose(W.ParadeStart, W.ParadeEnd, W.ParadeArcHeight, progress)
			if (pos - camPos).Magnitude <= W.ParadeCullDistance then
				local rootCf = CFrame.lookAt(pos, pos + fwd)
				for _, rp in sleigh do
					rp.part.CFrame = rootCf * rp.offset
				end
				for _, r in reindeer do
					local ph = clock * W.ParadeGallopSpeed + r.phase
					local rCf = rootCf
						* r.offset
						* CFrame.new(0, math.sin(ph) * W.ParadeGallopLift, 0)
						* CFrame.Angles(math.cos(ph) * W.ParadeGallopPitch, 0, 0)
					for _, rp in r.parts do
						rp.part.CFrame = rCf * rp.offset
					end
				end
				setParadeVisible(true)
			else
				setParadeVisible(false)
			end
		else
			setParadeVisible(false)
		end
	end)

	local function teardown()
		heartbeat:Disconnect()
	end
	folder.Destroying:Connect(teardown)
	folder.AncestryChanged:Connect(function()
		if not folder:IsDescendantOf(game) then
			teardown()
		end
	end)
end

return WonderFx
