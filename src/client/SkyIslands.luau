--!strict
-- Village magic (issue #215): floating sky islands, a Starlight Cocoa Deck gazebo,
-- and a spiral of pentatonic-chiming starlight stepping stones. Cosmetic, client-only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local SkyIslandsMath = require(ReplicatedStorage.Shared.SkyIslandsMath)
local ViewMath = require(ReplicatedStorage.Shared.ViewMath)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local BlobmasParts = require(script.Parent.BlobmasParts)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)

local CFG = Config.Season.Islands
local STONES = CFG.Stones
local MIX = Config.SoundMix

local Block, Cylinder, Wedge = BlobmasParts.Block, BlobmasParts.Cylinder, Enum.PartType.Wedge
local UPRIGHT = BlobmasParts.UPRIGHT
local SNOW, WHITE, RED, GOLD =
	BlobmasParts.SNOW, BlobmasParts.WHITE, BlobmasParts.RED, BlobmasParts.GOLD
local PINE, PINE_DARK, TRUNK = BlobmasParts.PINE, BlobmasParts.PINE_DARK, BlobmasParts.TRUNK
local ORANGE, COAL, BULBS = BlobmasParts.ORANGE, BlobmasParts.COAL, BlobmasParts.BULBS

local ROCK_SHADOW = Color3.fromRGB(28, 42, 82)
local ROCK_MID = Color3.fromRGB(58, 72, 108)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local ICE_CYAN = Color3.fromRGB(115, 225, 255)
local FROST = Color3.fromRGB(185, 235, 255)
local WOOD = Color3.fromRGB(120, 82, 52)
local WOOD_DARK = Color3.fromRGB(82, 54, 36)
local BRASS = Color3.fromRGB(212, 172, 78)
local COCOA = Color3.fromRGB(72, 42, 24)
local GRASS = Color3.fromRGB(92, 188, 92)
local CLOUD_STONE = Color3.fromRGB(238, 246, 255)

type IslandAnim = {
	center: Vector3,
	ringY: number,
	ringRadius: number,
	ringParts: { Part },
	effects: { Instance },
	active: boolean,
}
type StoneAnim = { rim: Part, rest: CFrame, phase: number }
type ChimeVoice = { sound: Sound, anchor: Attachment }

local SkyIslands = {}

local function solid(p: Part): Part
	p.CanCollide = true
	return p
end

local function makeLight(parent: Instance, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = WARM_GLOW, brightness, range
	light.Parent = parent
end

local function makeEmitter(
	parent: Instance,
	color: ColorSequence,
	size: NumberSequence,
	life: NumberRange,
	speed: NumberRange,
	spread: number,
	rate: number
): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Color, em.Size, em.Lifetime, em.Speed = color, size, life, speed
	em.SpreadAngle = Vector2.new(spread, spread)
	em.Rate = rate
	em.Parent = parent
	return em
end

local function addUnderside(
	B: BlobmasParts.Builder,
	center: Vector3,
	r: number,
	icicles: number,
	rng: Random
)
	local base = CFrame.new(center)
	B.disc(base, -2.8, 1.8, r * 1.82, ROCK_MID, Enum.Material.Slate)
	for _, tier in
		{
			{ w = 1.15, h = 3.6, y = -4.4, m = Enum.Material.Rock },
			{ w = 0.52, h = 3.2, y = -7.2, m = Enum.Material.Slate },
		}
	do
		local cf = base * CFrame.new(0, tier.y, 0) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		B.part(Block, Vector3.new(r * tier.w, tier.h, r * tier.w), cf, ROCK_SHADOW, tier.m)
	end
	for i = 0, 3 do
		local a = i * math.pi / 2 + rng:NextNumber(-0.15, 0.15)
		local cf = base
			* CFrame.Angles(0, a, 0)
			* CFrame.new(0, -4.6, r * 0.58)
			* CFrame.Angles(math.pi, 0, 0)
		B.part(
			Wedge,
			Vector3.new(r * 0.65, 4.6, r * 0.62),
			cf,
			if i % 2 == 0 then ROCK_MID else ROCK_SHADOW,
			Enum.Material.Rock
		)
	end
	for i = 1, icicles do
		local a = (i / icicles) * 2 * math.pi + rng:NextNumber(-0.25, 0.25)
		local dist, len = r * rng:NextNumber(0.32, 0.65), rng:NextNumber(3.4, 5.4)
		local at = base * CFrame.new(math.cos(a) * dist, -2.8 - len / 2, math.sin(a) * dist)
		B.part(
			Wedge,
			Vector3.new(1.1, len, 1.1),
			at * CFrame.Angles(math.pi, a, 0),
			ICE_CYAN,
			Enum.Material.Glass
		).Transparency =
			0.35
		B.part(
			Block,
			Vector3.new(0.28, len * 0.72, 0.28),
			at * CFrame.new(0, len * 0.08, 0),
			ICE_CYAN,
			Enum.Material.Neon
		).Transparency =
			0.2
	end
end

local function addStardustRing(
	B: BlobmasParts.Builder,
	center: Vector3,
	r: number,
	effects: { Instance }
): ({ Part }, number, number)
	local ringY, ringR = center.Y - CFG.RingDrop, r * 0.92
	local segLen = (2 * math.pi * ringR / CFG.RingSegments) * 0.62
	local parts: { Part } = {}
	for i = 1, CFG.RingSegments do
		local a = (i - 1) / CFG.RingSegments * 2 * math.pi
		local cf = CFrame.new(center.X + math.cos(a) * ringR, ringY, center.Z + math.sin(a) * ringR)
			* CFrame.Angles(0, -a, 0)
		local seg =
			B.part(Block, Vector3.new(0.28, 0.24, segLen), cf, WARM_GLOW, Enum.Material.Neon)
		seg.Transparency = 0.15
		table.insert(parts, seg)
	end
	local hub = B.part(
		Block,
		Vector3.new(ringR * 1.9, 0.4, ringR * 1.9),
		CFrame.new(center.X, ringY, center.Z),
		WARM_GLOW
	)
	hub.Transparency = 1
	local dust = makeEmitter(
		hub,
		ColorSequence.new(WARM_GLOW, WHITE),
		NumberSequence.new(0.3, 0),
		NumberRange.new(1.4, 2.4),
		NumberRange.new(0.8, 1.8),
		35,
		CFG.StardustRate
	)
	dust.LightEmission = 0.9
	table.insert(effects, dust)
	return parts, ringY, ringR
end

local function addMiniPine(
	B: BlobmasParts.Builder,
	base: CFrame,
	scale: number,
	rng: Random,
	holiday: boolean
)
	B.disc(base, 0, 1.4 * scale, 0.9 * scale, TRUNK)
	local y = 1.2 * scale
	for i, w in { 4.4, 3.1 } do
		local width, height = w * scale, 2.2 * scale
		B.disc(base, y, height, width, if i == 1 then PINE else PINE_DARK)
		if holiday then
			B.disc(
				base,
				y + height - 0.2 * scale,
				0.35 * scale,
				width * 0.85,
				SNOW,
				Enum.Material.Snow
			)
			local a = rng:NextNumber(0, 2 * math.pi)
			local pos = CFrame.new(
				math.cos(a) * width * 0.48,
				y + height * 0.45,
				math.sin(a) * width * 0.48
			)
			B.bulb(base * pos, BlobmasParts.pick(rng, BULBS), 0.48 * scale)
		end
		y += height * 0.78
	end
	if holiday then
		B.bulb(base * CFrame.new(0, y + 0.35 * scale, 0), WARM_GLOW, 0.65 * scale)
	end
end

local function addBrazier(B: BlobmasParts.Builder, base: CFrame, effects: { Instance })
	B.disc(base, 0, 1.2, 1.4, ROCK_MID, Enum.Material.Slate)
	B.disc(base, 1.2, 0.8, 2.4, COAL, Enum.Material.Metal)
	local coal = B.disc(base, 1.9, 0.35, 1.8, WARM_GLOW, Enum.Material.Neon)
	local fire = Instance.new("Fire")
	fire.Color, fire.SecondaryColor, fire.Size, fire.Heat =
		WARM_GLOW, ORANGE, CFG.BrazierFireSize, CFG.BrazierFireHeat
	fire.Parent = coal
	makeLight(coal, CFG.BrazierLightRange, CFG.BrazierLightBrightness)
	table.insert(effects, fire)
end

local function buildSmallIsland(
	B: BlobmasParts.Builder,
	spec: { Center: Vector3, Radius: number, Seed: number },
	holiday: boolean
): IslandAnim
	local rng, base, r = Random.new(spec.Seed), CFrame.new(spec.Center), spec.Radius
	local topColor = if holiday then SNOW else GRASS
	local topMat = if holiday then Enum.Material.Snow else Enum.Material.Grass
	solid(B.disc(base, -1.2, 1.2, r * 2, topColor, topMat))
	addUnderside(B, spec.Center, r, if holiday then 3 else 0, rng)
	local effects: { Instance } = {}
	local ringParts, ringY, ringR = addStardustRing(B, spec.Center, r, effects)
	for i = 1, 2 do
		local a = rng:NextNumber(0, math.pi) + i * math.pi
		local at = base * CFrame.new(math.cos(a) * r * 0.55, 0, math.sin(a) * r * 0.55)
		addMiniPine(B, at, rng:NextNumber(0.85, 1.15), rng, holiday)
	end
	addBrazier(B, base * CFrame.new(r * 0.12, 0, -r * 0.15), effects)
	return {
		center = spec.Center,
		ringY = ringY,
		ringRadius = ringR,
		ringParts = ringParts,
		effects = effects,
		active = true,
	}
end

local function addTelescope(B: BlobmasParts.Builder, base: CFrame)
	for i = 0, 2 do
		local leg = base
			* CFrame.Angles(0, i * (2 * math.pi / 3), 0)
			* CFrame.new(0, 1.6, 0.55)
			* CFrame.Angles(math.rad(-18), 0, 0)
		B.part(Cylinder, Vector3.new(3.4, 0.18, 0.18), leg * UPRIGHT, WOOD_DARK)
	end
	local scope = base * CFrame.new(0, 3.3, 0) * CFrame.Angles(math.rad(18), 0, 0)
	local rot = CFrame.Angles(0, math.rad(90), 0)
	B.part(Cylinder, Vector3.new(3.6, 0.58, 0.58), scope * rot, BRASS, Enum.Material.Metal)
	B.part(
		Cylinder,
		Vector3.new(0.45, 0.72, 0.72),
		scope * CFrame.new(0, 0, -1.8) * rot,
		GOLD,
		Enum.Material.Metal
	)
end

local function addBench(B: BlobmasParts.Builder, base: CFrame)
	B.part(Block, Vector3.new(4.8, 0.35, 1.5), base * CFrame.new(0, 1.5, 0), WOOD)
	B.part(Block, Vector3.new(4.8, 1.4, 0.3), base * CFrame.new(0, 2.35, 0.65), WOOD_DARK)
	for _, x in { -1.9, 1.9 } do
		B.part(Block, Vector3.new(0.35, 1.5, 1.3), base * CFrame.new(x, 0.75, 0), WOOD_DARK)
	end
end

local function addCocoaTable(B: BlobmasParts.Builder, base: CFrame, effects: { Instance })
	B.disc(base, 0, 2.7, 0.9, WOOD_DARK)
	B.disc(base, 2.6, 0.35, 4.4, WOOD, Enum.Material.WoodPlanks)
	for i, a in { 0.4, 2.5, 4.6 } do
		local mug = base * CFrame.new(math.cos(a) * 1.15, 2.95, math.sin(a) * 1.15)
		B.disc(mug, 0, 0.75, 0.58, if i == 2 then RED else WHITE)
		local cocoa = B.disc(mug, 0.72, 0.08, 0.48, COCOA)
		if i <= 2 then
			local steam = makeEmitter(
				cocoa,
				ColorSequence.new(WHITE),
				NumberSequence.new(0.18, 0.55),
				NumberRange.new(1.1, 1.8),
				NumberRange.new(1.2, 2.1),
				14,
				CFG.SteamRate
			)
			steam.Transparency = NumberSequence.new(0.45, 1)
			table.insert(effects, steam)
		end
	end
end

local function buildCocoaDeck(
	B: BlobmasParts.Builder,
	entranceAngle: number,
	holiday: boolean
): IslandAnim
	local spec = CFG.Deck
	local rng, r, base = Random.new(spec.Seed), spec.Radius, CFrame.new(spec.Center)
	-- Solid grass/snow rim + slightly raised wooden deck floor so stepping onto the deck feels crisp.
	local topColor = if holiday then SNOW else GRASS
	local topMat = if holiday then Enum.Material.Snow else Enum.Material.Grass
	solid(B.disc(base, -1.25, 1.2, r * 2, topColor, topMat))
	solid(B.disc(base, -0.5, 0.5, r * 1.72, WOOD, Enum.Material.WoodPlanks))
	addUnderside(B, spec.Center, r, if holiday then 4 else 0, rng)

	local effects: { Instance } = {}
	local ringParts, ringY, ringR = addStardustRing(B, spec.Center, r, effects)

	-- Six-sided wooden gazebo; side 1 faces entranceAngle and stays open (no railing).
	local sides, gazR, postH = 6, r * 0.72, 9.2
	local step = 2 * math.pi / sides
	local posts: { Vector3 } = {}
	for i = 0, sides - 1 do
		local a = entranceAngle - step / 2 + i * step
		local p = Vector3.new(math.cos(a) * gazR, 0, math.sin(a) * gazR)
		table.insert(posts, p)
		B.part(
			Block,
			Vector3.new(0.65, postH, 0.65),
			base * CFrame.new(p.X, postH / 2, p.Z),
			WOOD_DARK
		)
	end
	for i = 1, sides do
		local p1, p2 = posts[i], posts[i % sides + 1]
		local mid, span = (p1 + p2) / 2, (p2 - p1).Magnitude
		local edgeCF = base * CFrame.lookAt(mid, Vector3.zero)
		if i ~= 1 then
			B.part(Block, Vector3.new(span, 0.35, 0.35), edgeCF * CFrame.new(0, 2.7, 0), WOOD_DARK)
			if holiday then
				B.part(
					Block,
					Vector3.new(span, 0.22, 0.42),
					edgeCF * CFrame.new(0, 2.95, 0),
					SNOW,
					Enum.Material.Snow
				)
			end
		end
		local roofCF = base
			* CFrame.lookAt(
				mid * 0.56 + Vector3.new(0, postH + 1.5, 0),
				Vector3.new(0, postH + 3.4, 0)
			)
		B.part(Block, Vector3.new(span * 0.68, 0.4, gazR * 1.05), roofCF, WOOD)
		if holiday then
			B.part(
				Block,
				Vector3.new(span * 0.66, 0.32, gazR * 1.02),
				roofCF * CFrame.new(0, 0.34, 0),
				SNOW,
				Enum.Material.Snow
			)
		end
		B.bulb(edgeCF * CFrame.new(0, postH - 0.3, 0), WARM_GLOW, 0.65)
	end
	makeLight(
		B.bulb(base * CFrame.new(0, postH - 0.6, 0), WARM_GLOW, 1.1),
		CFG.GazeboLightRange,
		1.5
	)
	B.bulb(base * CFrame.new(0, postH + 3.7, 0), GOLD, 1.4)

	addCocoaTable(B, base, effects)
	for _, sign in { 1, -1 } do
		local ba = entranceAngle + sign * 2.1
		local bat = Vector3.new(math.cos(ba) * (gazR - 2.3), 0, math.sin(ba) * (gazR - 2.3))
		addBench(B, base * CFrame.lookAt(bat, Vector3.zero))
		local ta = entranceAngle + sign * 1.1
		local tat = Vector3.new(math.cos(ta) * (gazR - 1.4), 0, math.sin(ta) * (gazR - 1.4))
		addTelescope(B, base * CFrame.lookAt(tat, tat * 2))
		local pa = entranceAngle + sign * 2.6
		addMiniPine(
			B,
			base * CFrame.new(math.cos(pa) * (r - 1.5), 0, math.sin(pa) * (r - 1.5)),
			0.85,
			rng,
			holiday
		)
	end

	return {
		center = spec.Center,
		ringY = ringY,
		ringRadius = ringR,
		ringParts = ringParts,
		effects = effects,
		active = true,
	}
end

local function makeChimePool(): ({ ChimeVoice }, (Vector3, number) -> ())
	local voices: { ChimeVoice } = {}
	for i = 1, STONES.ChimeVoices do
		local anchor = Instance.new("Attachment")
		anchor.Name = "StarlightChime" .. i
		anchor.Parent = workspace.Terrain
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Volume =
			"Chime", "rbxassetid://" .. Config.Sounds.CoinDing.Id, STONES.ChimeVolume
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance, sound.RollOffMaxDistance = MIX.RollOffMin, MIX.RollOffMax
		sound.Parent = anchor
		table.insert(voices, { sound = sound, anchor = anchor })
	end
	local nextVoice = 1
	return voices,
		function(at: Vector3, pitch: number)
			local group = SoundFx.SfxGroup()
			if not group then
				return
			end
			local voice = voices[nextVoice]
			nextVoice = nextVoice % #voices + 1
			if voice.sound.SoundGroup ~= group then
				voice.sound.SoundGroup = group
			end
			voice.anchor.WorldPosition = at
			voice.sound.PlaybackSpeed, voice.sound.TimePosition = pitch, 0
			voice.sound:Play()
		end
end

local function buildSteppingStones(
	B: BlobmasParts.Builder,
	slots: { SkyIslandsMath.StoneSlot },
	playChime: (Vector3, number) -> (),
	holiday: boolean
): { StoneAnim }
	local player = Players.LocalPlayer
	local anims: { StoneAnim } = {}
	local lastHit: { [number]: number } = {}
	local stoneColor = if holiday then FROST else CLOUD_STONE
	for _, slot in slots do
		local cf = CFrame.new(slot.position - Vector3.new(0, STONES.StoneHeight / 2, 0)) * UPRIGHT
		local top = solid(
			B.part(
				Cylinder,
				Vector3.new(STONES.StoneHeight, STONES.StoneWidth, STONES.StoneWidth),
				cf,
				stoneColor,
				Enum.Material.Glass
			)
		)
		top.Transparency, top.CanTouch = 0.25, true
		local rimCf = cf * CFrame.new(-STONES.StoneHeight * 0.35, 0, 0)
		local rim = B.part(
			Cylinder,
			Vector3.new(0.24, STONES.StoneWidth + 0.35, STONES.StoneWidth + 0.35),
			rimCf,
			if slot.index % 2 == 1 then ICE_CYAN else WARM_GLOW,
			Enum.Material.Neon
		)
		local pitch = SkyIslandsMath.pentatonicPitch(
			slot.index,
			STONES.ChimeBaseSpeed,
			STONES.PentatonicSteps
		)
		top.Touched:Connect(function(hit: BasePart)
			local char = player.Character
			if not char or not hit:IsDescendantOf(char) then
				return
			end
			local now = os.clock()
			if now - (lastHit[slot.index] or -math.huge) < STONES.ChimeCooldown then
				return
			end
			lastHit[slot.index] = now
			playChime(top.Position, pitch)
		end)
		table.insert(
			anims,
			{ rim = rim, rest = rimCf, phase = slot.index * STONES.RimBobPhaseStep }
		)
	end
	return anims
end

-- True inside the stepping-stone spiral base so ground decor fill never drops trees on the start.
function SkyIslands.covers(p: Vector3): boolean
	local d = CFG.Deck.Center
	return Vector3.new(p.X - d.X, 0, p.Z - d.Z).Magnitude < CFG.SkipRadius
end

function SkyIslands.build(decorFolder: Folder)
	local holiday = WorldMath.Style() == "holiday"
	local folder = Instance.new("Folder")
	folder.Name = "SkyIslands"
	folder.Parent = decorFolder
	local B = BlobmasParts.makeBuilder(folder)

	local slots = SkyIslandsMath.spiralStones({
		center = CFG.Deck.Center,
		count = STONES.Count,
		startY = STONES.StartY,
		endY = CFG.Deck.Center.Y,
		startRadius = STONES.Radius,
		endRadius = STONES.EndRadius,
		startAngle = STONES.StartAngle,
		turns = STONES.Turns,
	})
	local entranceAngle = if #slots > 0 then slots[#slots].angle else STONES.StartAngle
	local islands: { IslandAnim } = { buildCocoaDeck(B, entranceAngle, holiday) }
	for _, spec in CFG.Small do
		table.insert(islands, buildSmallIsland(B, spec, holiday))
	end
	local voices, playChime = makeChimePool()
	-- Stones hold still so every player stands on the same spot; only their glowing rims bob.
	-- shortcut: the colliders exist on clients only (characters are client-owned, so this
	-- works); add server colliders if a server-owned assembly ever needs to land here.
	local stones = buildSteppingStones(B, slots, playChime, holiday)
	local deckCenter = CFG.Deck.Center
	local grouped = false

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		if not grouped then
			local group = SoundFx.SfxGroup()
			if group then
				for _, v in voices do
					v.sound.SoundGroup = group
				end
				grouped = true
			end
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local camPos, now = camera.CFrame.Position, workspace:GetServerTimeNow()
		local reduced = PopImpact.ReducedMotion()
		local spin = now * CFG.RingSpinSpeed
		local view = ViewMath.of(camera)

		if (camPos - deckCenter).Magnitude <= CFG.CullDistance then
			local w = 2 * math.pi * STONES.RimBobHz
			for _, stone in stones do
				if not ViewMath.sees(view, stone.rest.Position, STONES.StoneWidth) then
					continue
				end
				-- The rim is a sideways cylinder, so its local X axis points up.
				local dy = if reduced
					then 0
					else math.sin(now * w + stone.phase) * STONES.RimBobStuds
				stone.rim.CFrame = stone.rest * CFrame.new(dy, 0, 0)
			end
		end

		for _, island in islands do
			local near = (camPos - island.center).Magnitude <= CFG.CullDistance
			if near ~= island.active then
				island.active = near
				for _, fx in island.effects do
					if fx:IsA("ParticleEmitter") or fx:IsA("Fire") then
						fx.Enabled = near
					end
				end
			end
			local reach = island.ringRadius + CFG.RingDrop
			if near and not reduced and ViewMath.sees(view, island.center, reach) then
				local count = #island.ringParts
				for i, seg in island.ringParts do
					local a = spin + (i - 1) / count * 2 * math.pi
					seg.CFrame = CFrame.new(
						island.center.X + math.cos(a) * island.ringRadius,
						island.ringY,
						island.center.Z + math.sin(a) * island.ringRadius
					) * CFrame.Angles(0, -a, 0)
				end
			end
		end
	end)

	-- The chime anchors live under Terrain, so the folder's own Destroy won't reach them.
	folder.Destroying:Connect(function()
		connection:Disconnect()
		for _, v in voices do
			v.anchor:Destroy()
		end
	end)
end

return SkyIslands
