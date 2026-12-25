--!strict
-- Bubble Lagoon (issue #332): fourth coin-gated world past Candy Cliffs.
-- Pastel water-park island: shallow lagoon ring, bubble domes, coral-like rounded rocks,
-- and floating bubble rings. Client-only, 0 ParticleEmitters, 89 parts at most.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local LodgeMath = require(ReplicatedStorage.Shared.LodgeMath)
local ViewMath = require(ReplicatedStorage.Shared.ViewMath)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local BlobmasParts = require(script.Parent.BlobmasParts)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local CFG = Config.Worlds.BubbleLagoon
local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT, SNOW, WHITE = BlobmasParts.UPRIGHT, BlobmasParts.SNOW, BlobmasParts.WHITE

local SAND_OUTER = Color3.fromRGB(252, 238, 212) -- pearl shore sand
local SAND_MID = Color3.fromRGB(255, 220, 206) -- peach-coral terrace
local SAND_DECK = Color3.fromRGB(252, 244, 226) -- warm cream deck
local LAGOON_BED = Color3.fromRGB(132, 224, 235)
local LAGOON_WATER = Color3.fromRGB(108, 228, 246)
local FOAM = Color3.fromRGB(224, 252, 255)
local AQUA = Color3.fromRGB(168, 236, 255)
local MINT = Color3.fromRGB(164, 244, 224)
local PINK = Color3.fromRGB(255, 186, 216)
local LILAC = Color3.fromRGB(214, 192, 255)
local CORAL = Color3.fromRGB(255, 156, 174)
local PEACH = Color3.fromRGB(255, 196, 154)
local PEARL_GLOW = Color3.fromRGB(255, 242, 188)

local DOME_SPECS = {
	{
		x = 0,
		z = 5.8,
		baseD = 7.6,
		dome = Vector3.new(6.8, 6.2, 6.8),
		core = 2.0,
		baseColor = PINK,
		glassColor = AQUA,
		glowColor = PEARL_GLOW,
		side = Vector3.new(3.6, 1.4, -1.6),
		sideR = 1.6,
	},
	{
		x = -7.4,
		z = 1.8,
		baseD = 4.8,
		dome = Vector3.new(4.3, 3.9, 4.3),
		core = 1.2,
		baseColor = LILAC,
		glassColor = LILAC,
		glowColor = AQUA,
		side = Vector3.new(-2.2, 1.0, -1.2),
		sideR = 1.1,
	},
	{
		x = 7.4,
		z = 1.8,
		baseD = 4.8,
		dome = Vector3.new(4.3, 3.9, 4.3),
		core = 1.2,
		baseColor = MINT,
		glassColor = MINT,
		glowColor = PINK,
		side = Vector3.new(2.2, 1.0, -1.2),
		sideR = 1.1,
	},
}

local CORAL_CLUSTERS = {
	{ x = -15.5, z = -10.5, yaw = 0.4, main = CORAL, tip = PEACH },
	{ x = 15.5, z = -10.5, yaw = -0.4, main = LILAC, tip = PINK },
	{ x = -18.8, z = 2.5, yaw = 1.3, main = PEACH, tip = PEARL_GLOW },
	{ x = 18.8, z = 2.5, yaw = -1.3, main = MINT, tip = AQUA },
	{ x = -12.5, z = 14.2, yaw = 2.2, main = PINK, tip = LILAC },
	{ x = 12.5, z = 14.2, yaw = -2.2, main = CORAL, tip = MINT },
}

local RING_SPECS = {
	{
		offset = Vector3.new(0, 11.6, 5.8),
		tilt = CFrame.new(),
		radius = 4.6,
		count = 8,
		size = 1.25,
		phase = 0,
		dir = 1,
	},
	{
		offset = Vector3.new(-14.5, 6.8, -3.5),
		tilt = CFrame.Angles(math.rad(16), 0, math.rad(12)),
		radius = 3.2,
		count = 6,
		size = 1.05,
		phase = 1.8,
		dir = -1,
	},
	{
		offset = Vector3.new(14.5, 6.8, -3.5),
		tilt = CFrame.Angles(math.rad(16), 0, math.rad(-12)),
		radius = 3.2,
		count = 6,
		size = 1.05,
		phase = 3.6,
		dir = 1,
	},
}

local FLOAT_BUBBLES = {
	{ pos = Vector3.new(-9.8, 7.8, -8.5), size = 1.8, color = AQUA, phase = 0.2 },
	{ pos = Vector3.new(9.8, 8.2, -8.5), size = 1.6, color = PINK, phase = 1.4 },
	{ pos = Vector3.new(-11.2, 9.4, 8.6), size = 2.0, color = MINT, phase = 2.5 },
	{ pos = Vector3.new(11.2, 9.0, 8.6), size = 1.7, color = LILAC, phase = 3.7 },
	{ pos = Vector3.new(-4.6, 11.4, 1.5), size = 1.3, color = PEARL_GLOW, phase = 4.8 },
	{ pos = Vector3.new(4.6, 11.1, 1.5), size = 1.4, color = AQUA, phase = 5.6 },
}

local RING_COLORS = { AQUA, PINK, MINT, LILAC }

type RingAnim = {
	origin: CFrame,
	radius: number,
	phase: number,
	dir: number,
	parts: { Part },
}
type BubbleAnim = { part: Part, rest: CFrame, phase: number }

local BubbleLagoon = {}

function BubbleLagoon.covers(p: Vector3): boolean
	return LodgeMath.covers(p, CFG)
end

local function makeBubble(
	B: BlobmasParts.Builder,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	transparency: number
): Part
	local p = B.part(Ball, size, cf, color, Enum.Material.Glass)
	p.Transparency = transparency
	return p
end

local function positionRing(ring: RingAnim, spin: number, dy: number)
	local count = #ring.parts
	local center = ring.origin * CFrame.new(0, dy, 0)
	for i, orb in ring.parts do
		local angle = spin * ring.dir + (i - 1) / count * 2 * math.pi
		orb.CFrame = center
			* CFrame.new(math.cos(angle) * ring.radius, 0, math.sin(angle) * ring.radius)
	end
end

function BubbleLagoon.build(parentFolder: Folder, ground: Instance?)
	local holiday = WorldMath.Style() == "holiday"
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "BubbleLagoon", parentFolder

	local surfaces: { Instance } = { workspace.Terrain }
	if ground then
		table.insert(surfaces, ground)
	end
	local rawBase = LodgeMath.baseCFrame(CFG)
	local baseY, skirt =
		GroundSnap.fit(GroundSnap.sample(LodgeMath.groundSamplePoints(rawBase, CFG), surfaces))
	local base = rawBase + Vector3.new(0, baseY, 0)
	local deck = base * CFrame.new(0, CFG.HillHeight, 0)
	local B = BlobmasParts.makeBuilder(folder)

	-- Outer shore rim, shallow lagoon ring and stepped pastel island deck (non-overlapping Y layers).
	local outerR, midR, deckR = CFG.HillRadii[1], CFG.HillRadii[2], CFG.HillRadii[3]
	local shore = B.disc(base, -skirt, 0.55 + skirt, outerR * 2, SAND_OUTER)
	shore.CanCollide = true
	if holiday then
		B.disc(base, 0.55, 0.1, outerR * 2.03, SNOW, Enum.Material.Snow)
	end
	local bed = B.disc(base, 0.55, 0.2, (outerR - 2.1) * 2, LAGOON_BED)
	bed.CanCollide = true
	local water = B.disc(base, 0.76, 0.42, (outerR - 1.7) * 2, LAGOON_WATER, Enum.Material.Glass)
	water.Transparency = 0.42
	local foam = B.disc(base, 1.19, 0.12, (midR + 0.9) * 2, FOAM, Enum.Material.Neon)
	foam.Transparency = 0.55

	local midH = CFG.HillHeight * 0.52
	local lower = B.disc(base, 0.75, midH - 0.75, midR * 2, SAND_MID)
	lower.CanCollide = true
	local upper = B.disc(base, midH, CFG.HillHeight - midH, deckR * 2, SAND_DECK)
	upper.CanCollide = true
	local inlay = B.disc(deck, 0, 0.12, (deckR - 0.9) * 2, MINT)
	inlay.CanCollide = true
	local medallion = B.disc(deck, 0.12, 0.08, 10.4, SAND_DECK)
	medallion.CanCollide = true

	-- Walkable pastel boardwalk stairs + coral handrails across the shallow lagoon.
	for _, step in LodgeMath.stairSteps(CFG) do
		local h = step.topY + skirt -- reach down to the ground so no step floats
		local body = B.part(
			Block,
			Vector3.new(CFG.StairWidth, h, step.depth + 0.2),
			base * CFrame.new(0, step.topY - h / 2, step.z),
			if step.isRed then MINT else LILAC
		)
		body.CanCollide = true
	end
	local startPos = Vector3.new(0, 2.4, CFG.StairStartZ)
	local endPos = Vector3.new(0, CFG.HillHeight + 2.4, CFG.StairEndZ)
	local railLen = (endPos - startPos).Magnitude
	for _, side in { -1, 1 } do
		local rx = side * (CFG.StairWidth / 2 + 0.25)
		local off = Vector3.new(rx, 0, 0)
		local rail = B.part(
			Block,
			Vector3.new(0.45, 0.45, railLen + 0.1),
			base * CFrame.lookAt((startPos + endPos) / 2 + off, endPos + off),
			CORAL
		)
		rail.CanCollide = true
		for _, t in { 0, 1 } do
			local z = CFG.StairStartZ + (CFG.StairEndZ - CFG.StairStartZ) * t
			local y = CFG.HillHeight * t
			B.part(
				Cylinder,
				Vector3.new(2.7, 0.48, 0.48),
				base * CFrame.new(rx, y + 1.35, z) * UPRIGHT,
				WHITE
			)
			B.bulb(base * CFrame.new(rx, y + 2.9, z), PEARL_GLOW, 0.95)
		end
	end

	-- Three translucent pastel bubble domes (center dome at +Z so the arrival plaza stays clear).
	for _, spec in DOME_SPECS do
		local at = deck * CFrame.new(spec.x, 0.12, spec.z)
		local pad = B.disc(at, 0, 0.65, spec.baseD, spec.baseColor)
		pad.CanCollide = true
		local domeCf = at * CFrame.new(0, 0.45 + spec.dome.Y * 0.36, 0)
		makeBubble(B, spec.dome, domeCf, spec.glassColor, 0.5)
		B.bulb(at * CFrame.new(0, 0.65 + spec.core * 0.65, 0), spec.glowColor, spec.core)
		makeBubble(B, Vector3.one * spec.sideR, at * CFrame.new(spec.side), spec.glassColor, 0.45)
	end

	-- Coral-like rounded rock clusters nestled around the shallow lagoon ring.
	for _, cluster in CORAL_CLUSTERS do
		local at = base * CFrame.new(cluster.x, 0.75, cluster.z) * CFrame.Angles(0, cluster.yaw, 0)
		B.part(Ball, Vector3.new(4.4, 2.6, 3.8), at * CFrame.new(0, 0.85, 0), cluster.main)
		B.part(Ball, Vector3.new(2.5, 3.2, 2.5), at * CFrame.new(-1.5, 1.3, 0.6), cluster.tip)
		B.part(Ball, Vector3.new(2.1, 2.5, 2.1), at * CFrame.new(1.6, 1.0, -0.5), cluster.main)
		B.part(Ball, Vector3.new(1.7, 1.5, 1.7), at * CFrame.new(0.4, 2.0, 0.8), cluster.tip)
	end

	-- Floating bubble rings and bobbing accent bubbles (motion respects PopImpact.ReducedMotion).
	local rings: { RingAnim } = {}
	for _, spec in RING_SPECS do
		local origin = base * CFrame.new(spec.offset) * spec.tilt
		local parts: { Part } = {}
		for i = 1, spec.count do
			local color = RING_COLORS[(i - 1) % #RING_COLORS + 1]
			local orb = if i % 2 == 0
				then B.bulb(origin, color, spec.size * 0.72)
				else makeBubble(B, Vector3.one * spec.size, origin, color, 0.42)
			table.insert(parts, orb)
		end
		local ring: RingAnim = {
			origin = origin,
			radius = spec.radius,
			phase = spec.phase,
			dir = spec.dir,
			parts = parts,
		}
		positionRing(ring, 0, 0)
		table.insert(rings, ring)
	end

	local bubbles: { BubbleAnim } = {}
	for _, spec in FLOAT_BUBBLES do
		local rest = base * CFrame.new(spec.pos)
		local orb = makeBubble(B, Vector3.one * spec.size, rest, spec.color, 0.45)
		table.insert(bubbles, { part = orb, rest = rest, phase = spec.phase })
	end

	local centerPos = base.Position
	local reach = 24 -- studs from the center to the farthest ring or bubble
	local settled = true
	local connection = RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		if
			not camera
			or (camera.CFrame.Position - centerPos).Magnitude > CFG.CullDistance
			or not ViewMath.sees(ViewMath.of(camera), centerPos, reach)
		then
			return
		end
		if PopImpact.ReducedMotion() then
			if not settled then
				for _, ring in rings do
					positionRing(ring, 0, 0)
				end
				for _, bubble in bubbles do
					bubble.part.CFrame = bubble.rest
				end
				settled = true
			end
			return
		end
		settled = false
		local now = workspace:GetServerTimeNow()
		local spin = now * CFG.RingSpinSpeed
		local w = 2 * math.pi * CFG.BobHz
		for _, ring in rings do
			positionRing(ring, spin, math.sin(now * w + ring.phase) * CFG.BobStuds)
		end
		for _, bubble in bubbles do
			local dy = math.sin(now * w + bubble.phase) * CFG.BobStuds
			bubble.part.CFrame = bubble.rest * CFrame.new(0, dy, 0)
		end
	end)

	folder.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

return table.freeze(BubbleLagoon)
