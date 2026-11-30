--!strict
-- Blobmas Village: a walk-through snowy cottage square (issue #130). Cosmetic only.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdventBoard = require(script.Parent.AdventBoard)
local BlobmasParts = require(script.Parent.BlobmasParts)
local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.ChristmasVillageLayout)

local CREAM = Color3.fromRGB(245, 235, 210)
local TIMBER = Color3.fromRGB(120, 75, 45)
local BARN_RED = Color3.fromRGB(165, 45, 50)
local WARM_WINDOW = Color3.fromRGB(255, 200, 120)
local ICE_BLUE = Color3.fromRGB(175, 220, 245)
local FENCE_WHITE = Color3.fromRGB(240, 245, 250)
local LAMP_WARM = Color3.fromRGB(255, 180, 90)
local STRIPE_RED = Color3.fromRGB(200, 40, 55)
local STRIPE_WHITE = Color3.fromRGB(250, 250, 250)

local BUILD_BATCH = 30
local MAX_POINT_LIGHTS = 10

local WALL_PALETTE =
	{ CREAM, BARN_RED, TIMBER, BlobmasParts.GINGER, CREAM, Color3.fromRGB(210, 195, 170) }

export type VillageLifeParts = {
	center: Vector3,
	villageFolder: Folder,
	bulbs: { Part },
	chimneySmokes: { ParticleEmitter },
	pondIce: BasePart,
	pondCenter: Vector3,
	firePit: Vector3,
	tree: Vector3,
	doors: { Vector3 },
}

local ChristmasVillage = {}

function ChristmasVillage.build(decorFolder: Folder): (number, VillageLifeParts)
	local villageCfg = Config.Season.Village
	local center = villageCfg.Center
	local rng = Random.new(villageCfg.Seed)

	local villageFolder = Instance.new("Folder")
	villageFolder.Name = "BlobmasVillage"
	villageFolder.Parent = decorFolder

	local B = BlobmasParts.makeBuilder(villageFolder)
	local rawPart, rawDisc, rawBulb = B.part, B.disc, B.bulb
	local pick = BlobmasParts.pick
	local SNOW, RED, GOLD, PINE, PINE_DARK, TRUNK, BULBS =
		BlobmasParts.SNOW,
		BlobmasParts.RED,
		BlobmasParts.GOLD,
		BlobmasParts.PINE,
		BlobmasParts.PINE_DARK,
		BlobmasParts.TRUNK,
		BlobmasParts.BULBS

	local built = 0
	local lightCount = 0
	local bulbs: { Part } = {}
	local chimneySmokes: { ParticleEmitter } = {}
	local doors: { Vector3 } = {}

	local function bump(inst: Instance)
		if inst:IsA("BasePart") then
			built += 1
			if built % BUILD_BATCH == 0 then
				task.wait()
			end
		end
	end

	local function part(
		shape: Enum.PartType,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material?
	): Part
		local p = rawPart(shape, size, cframe, color, material)
		bump(p)
		return p
	end

	local function disc(
		base: CFrame,
		y: number,
		height: number,
		width: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local p = rawDisc(base, y, height, width, color, material)
		bump(p)
		return p
	end

	local function bulb(cframe: CFrame, color: Color3, size: number, tag: boolean?): Part
		local p = rawBulb(cframe, color, size)
		if tag == true then
			CollectionService:AddTag(p, "VillageTreeBulb")
		end
		table.insert(bulbs, p)
		bump(p)
		return p
	end

	local function collidePart(
		shape: Enum.PartType,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material?
	): Part
		local p = part(shape, size, cframe, color, material)
		p.CanCollide = true
		return p
	end

	local function maybeLight(parent: BasePart, brightness: number, range: number)
		if lightCount >= MAX_POINT_LIGHTS then
			return
		end
		lightCount += 1
		local light = Instance.new("PointLight")
		light.Brightness = brightness
		light.Range = range
		light.Color = LAMP_WARM
		light.Parent = parent
	end

	local origin = CFrame.new(center)

	-- Snowy village square
	part(
		BlobmasParts.Block,
		Vector3.new(56, 0.35, 56),
		origin * CFrame.new(0, 0.18, 0),
		SNOW,
		Enum.Material.Snow
	)

	local function centralTree(base: CFrame)
		collidePart(
			BlobmasParts.Cylinder,
			Vector3.new(5, 2.2, 2.2),
			base * CFrame.new(0, 2.75, 0) * BlobmasParts.UPRIGHT,
			TRUNK
		)
		local y = 5
		for i, width in { 14, 10.5, 7 } do
			local w, h = width, 4.2
			disc(base, y, h, w, if i == 2 then PINE_DARK else PINE)
			local tierRadius = w / 2 + 0.475
			for b = 0, 7 do
				local angle = b / 8 * 2 * math.pi + rng:NextNumber(-0.2, 0.2)
				bulb(
					base
						* CFrame.new(
							math.cos(angle) * tierRadius,
							y + h / 2,
							math.sin(angle) * tierRadius
						),
					pick(rng, BULBS),
					0.95,
					true
				)
			end
			y += h * 0.82
		end
		disc(base, y, 1, 5.5, SNOW, Enum.Material.Snow)
		local star = bulb(base * CFrame.new(0, y + 1 + 1.3, 0), GOLD, 2.6)
		CollectionService:AddTag(star, "VillageTreeStar")
	end

	centralTree(origin)

	local function wreathOnDoor(base: CFrame, wallZ: number)
		part(
			BlobmasParts.Cylinder,
			Vector3.new(0.35, 2.4, 2.4),
			base * CFrame.new(0, 2.4, wallZ) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(30, 110, 55)
		)
		bulb(base * CFrame.new(0.9, 2.5, wallZ), RED, 0.55, true)
		bulb(base * CFrame.new(-0.9, 2.5, wallZ), RED, 0.55, true)
		bulb(base * CFrame.new(0, 3.5, wallZ), GOLD, 0.5, true)
	end

	local function cottage(slot: Layout.CottageSlot, index: number)
		local scale = rng:NextNumber(0.88, 1.12)
		local wall = WALL_PALETTE[(index - 1) % #WALL_PALETTE + 1]
		local w, d, h = 7 * scale, 5.5 * scale, 4.2 * scale
		local base = CFrame.new(slot.position) * CFrame.Angles(0, slot.yaw, 0)

		collidePart(BlobmasParts.Block, Vector3.new(w, h, d), base * CFrame.new(0, h / 2, 0), wall)
		part(
			BlobmasParts.Block,
			Vector3.new(w + 0.35, 0.55, d + 0.35),
			base * CFrame.new(0, h + 0.2, 0),
			SNOW,
			Enum.Material.Snow
		)
		local roof = Vector3.new(w + 1.2, 0.55, d * 0.55)
		part(
			BlobmasParts.Block,
			roof,
			base * CFrame.new(0, h + 1.1, -d * 0.22) * CFrame.Angles(math.rad(-38), 0, 0),
			SNOW,
			Enum.Material.Snow
		)
		part(
			BlobmasParts.Block,
			roof,
			base * CFrame.new(0, h + 1.1, d * 0.22) * CFrame.Angles(math.rad(38), 0, 0),
			SNOW,
			Enum.Material.Snow
		)
		local frontZ = -d / 2 - 0.12
		local backZ = d / 2 + 0.12
		local doorPos = (base * CFrame.new(0, 0, frontZ)).Position
		table.insert(doors, Vector3.new(doorPos.X, 0, doorPos.Z))
		part(
			BlobmasParts.Block,
			Vector3.new(w + 0.35, 1.15, 0.35),
			base * CFrame.new(0, h + 0.55, frontZ + 0.2),
			SNOW,
			Enum.Material.Snow
		)
		part(
			BlobmasParts.Block,
			Vector3.new(w + 0.35, 1.15, 0.35),
			base * CFrame.new(0, h + 0.55, backZ),
			SNOW,
			Enum.Material.Snow
		)
		-- Gable ends: a mirrored wedge pair per end. The base sits inside the snow lid and the
		-- apex tucks ~0.3 studs into the roof underside (h + 0.751 + 0.172d at the ridge).
		local gableHalfDepth = d * 0.44
		local gableBottom = h + 0.3
		local gableH = (h + 0.751 + 0.172 * d + 0.3) - gableBottom
		for _, side in { -1, 1 } do
			for _, half in { -1, 1 } do
				part(
					Enum.PartType.Wedge,
					Vector3.new(0.3, gableH, gableHalfDepth),
					base
						* CFrame.new(
							side * (w / 2 + 0.05),
							gableBottom + gableH / 2,
							half * gableHalfDepth / 2
						)
						-- Wedge is tallest at local +Z; turn the +Z half so its tall edge meets the ridge.
						* CFrame.Angles(0, if half > 0 then math.pi else 0, 0),
					SNOW,
					Enum.Material.Snow
				)
			end
		end
		part(
			BlobmasParts.Block,
			Vector3.new(1.5 * scale, 2.8 * scale, 0.25),
			base * CFrame.new(0, 1.5 * scale, frontZ),
			Color3.fromRGB(85, 50, 30)
		)
		wreathOnDoor(base, frontZ - 0.15)

		for _, x in { -w * 0.28, w * 0.28 } do
			part(
				BlobmasParts.Block,
				Vector3.new(1.8 * scale, 1.6 * scale, 0.2),
				base * CFrame.new(x, 2.3 * scale, frontZ),
				WARM_WINDOW,
				Enum.Material.Neon
			)
		end

		local chim = part(
			BlobmasParts.Block,
			Vector3.new(1.1 * scale, 2.4 * scale, 1.1 * scale),
			base * CFrame.new(w * 0.32, h + 2, d * 0.25),
			Color3.fromRGB(100, 100, 110)
		)
		local smoke = Instance.new("ParticleEmitter")
		smoke.Color = ColorSequence.new(Color3.fromRGB(200, 200, 210))
		smoke.Size = NumberSequence.new(0.8)
		smoke.Lifetime = NumberRange.new(2.5, 4)
		smoke.Speed = NumberRange.new(1, 2)
		smoke.Rate = 3
		smoke.Transparency = NumberSequence.new(0.4, 1)
		smoke.SpreadAngle = Vector2.new(12, 12)
		smoke.Parent = chim
		table.insert(chimneySmokes, smoke)

		for side = -1, 1, 2 do
			part(
				BlobmasParts.Ball,
				Vector3.new(2.8 * scale, 1.2 * scale, 2 * scale),
				base * CFrame.new(side * w / 2 + side * 0.5, 0.5, 0),
				SNOW,
				Enum.Material.Snow
			)
		end
	end

	local slots = Layout.cottageSlots(center)
	for i, slot in slots do
		cottage(slot, i)
	end

	-- Frozen pond (offset from centre)
	local pondOffset = Vector3.new(18, 0, -14)
	local pondBase = origin * CFrame.new(pondOffset)
	local pondCenter = (origin * CFrame.new(pondOffset)).Position
	disc(pondBase, 0.05, 0.35, 13, SNOW, Enum.Material.Snow)
	part(
		BlobmasParts.Cylinder,
		Vector3.new(0.4, 11, 11),
		pondBase * CFrame.new(0, 0.22, 0) * BlobmasParts.UPRIGHT,
		ICE_BLUE,
		Enum.Material.Ice
	)
	-- Collision sheet flush with plaza ground (Y=0); visual ice sits higher.
	local pondIce = collidePart(
		BlobmasParts.Cylinder,
		Vector3.new(0.05, 11, 11),
		pondBase * CFrame.new(0, 0.025, 0) * BlobmasParts.UPRIGHT,
		ICE_BLUE,
		Enum.Material.Ice
	)
	pondIce.Name = "PondIce"
	pondIce.CanQuery = false

	local function stall(signText: string, position: Vector3)
		local base = CFrame.new(position)
		part(BlobmasParts.Block, Vector3.new(4.5, 2.8, 3), base * CFrame.new(0, 1.4, 0), TIMBER)
		local awningW = 5
		local stripeCount = 6
		local stripeW = awningW / stripeCount
		for i = 0, stripeCount - 1 do
			local stripe = if i % 2 == 0 then STRIPE_RED else STRIPE_WHITE
			local x = -awningW / 2 + stripeW * (i + 0.5)
			part(
				BlobmasParts.Block,
				Vector3.new(stripeW, 0.65, 1.05),
				base * CFrame.new(x, 3.12, -1.55) * CFrame.Angles(math.rad(-18), 0, 0),
				stripe
			)
		end
		local anchor =
			part(BlobmasParts.Block, Vector3.one, base * CFrame.new(0, 4.5, -2.8), STRIPE_RED)
		anchor.Transparency = 1
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(7, 2.2)
		gui.LightInfluence = 0
		gui.MaxDistance = 80
		gui.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = signText
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = BlobmasParts.WHITE
		label.TextStrokeColor3 = STRIPE_RED
		label.TextStrokeTransparency = 0
		label.Parent = gui
	end

	local cocoaPosition, cookiesPosition = Layout.stallPositions(center)
	stall("Hot Cocoa", cocoaPosition)
	stall("Cookies", cookiesPosition)

	-- Fire pit with warm light
	local pitBase = origin * CFrame.new(6, 0, 22)
	part(
		BlobmasParts.Cylinder,
		Vector3.new(0.5, 4.5, 4.5),
		pitBase * CFrame.new(0, 0.3, 0) * BlobmasParts.UPRIGHT,
		Color3.fromRGB(80, 80, 85)
	)
	for i = 0, 7 do
		local angle = i / 8 * 2 * math.pi
		part(
			BlobmasParts.Block,
			Vector3.new(0.7, 1.2, 0.7),
			pitBase * CFrame.new(math.cos(angle) * 2.6, 0.6, math.sin(angle) * 2.6),
			TIMBER
		)
	end
	local fireAnchor =
		part(BlobmasParts.Ball, Vector3.one, pitBase * CFrame.new(0, 1.2, 0), BlobmasParts.ORANGE)
	fireAnchor.Transparency = 1
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Parent = fireAnchor
	maybeLight(fireAnchor, 0.85, 18)

	-- Benches
	local function bench(at: CFrame)
		part(BlobmasParts.Block, Vector3.new(4, 0.45, 1.2), at * CFrame.new(0, 0.55, 0), TIMBER)
		part(
			BlobmasParts.Block,
			Vector3.new(0.35, 1.1, 1.2),
			at * CFrame.new(-1.7, 0.35, 0),
			TIMBER
		)
		part(BlobmasParts.Block, Vector3.new(0.35, 1.1, 1.2), at * CFrame.new(1.7, 0.35, 0), TIMBER)
	end
	bench(origin * CFrame.new(-6, 0, -20) * CFrame.Angles(0, math.rad(25), 0))
	bench(origin * CFrame.new(10, 0, -18) * CFrame.Angles(0, math.rad(-15), 0))

	-- Picket fence along the plaza-facing edge
	local toPlaza = (Vector3.new(0, 0, 0) - center).Unit
	local fenceStart = center + toPlaza * 38 + Vector3.new(-toPlaza.Z, 0, toPlaza.X) * 14
	local fencePosts: { Vector3 } = {}
	for i = 0, 10 do
		local t = i / 10
		local pos = fenceStart + (toPlaza * -1) * (t * 22) + toPlaza * (t * 4)
		table.insert(fencePosts, pos)
		collidePart(
			BlobmasParts.Block,
			Vector3.new(0.35, 2.4, 0.35),
			CFrame.new(pos + Vector3.new(0, 1.2, 0)),
			FENCE_WHITE
		)
	end
	for i = 1, #fencePosts - 1 do
		local a, b = fencePosts[i], fencePosts[i + 1]
		local span = b - a
		local mid = (a + b) / 2 + Vector3.new(0, 1.8, 0)
		part(
			BlobmasParts.Block,
			Vector3.new(0.2, 0.25, span.Magnitude),
			CFrame.lookAt(mid, mid + span),
			FENCE_WHITE
		)
	end

	-- Lamp posts near paths through the village
	local lampInset = 1.5
	local lamp1Offset = Vector3.new(28, 0, 36)
	local lamp1Flat = Vector3.new(lamp1Offset.X, 0, lamp1Offset.Z)
	local lamp1 = center + lamp1Flat.Unit * math.max(0, lamp1Flat.Magnitude - lampInset)
	local lampSpots = {
		lamp1,
		center + Vector3.new(38, 0, 8),
		center + Vector3.new(12, 0, 38),
		center + Vector3.new(-2, 0, 32),
	}
	for _, spot in lampSpots do
		local base = CFrame.new(spot)
		disc(base, 0, 6, 0.55, Color3.fromRGB(60, 60, 65))
		disc(base, 2.8, 0.7, 0.75, Color3.fromRGB(50, 50, 55))
		local lampTop = part(
			BlobmasParts.Ball,
			Vector3.one * 1.4,
			base * CFrame.new(0, 6.4, 0),
			LAMP_WARM,
			Enum.Material.Neon
		)
		maybeLight(lampTop, 0.55, 14)
	end

	-- Bulb strings between cottages
	for i = 1, #slots do
		local a = slots[i].position
		local b = slots[i % #slots + 1].position
		local span = (b - a).Magnitude
		local count = math.max(4, math.floor(span / 2.5))
		local stringY = 8
		local sag = 1.4
		local points: { Vector3 } = {}
		for j = 0, count do
			local t = j / count
			local drop = sag * (1 - (2 * t - 1) ^ 2)
			local p = a:Lerp(b, t) + Vector3.new(0, stringY - drop, 0)
			table.insert(points, p)
			bulb(CFrame.new(p), BULBS[(i + j) % #BULBS + 1], 0.65, true)
		end
		for j = 1, #points - 1 do
			local p0, p1 = points[j], points[j + 1]
			local seg = p1 - p0
			local len = seg.Magnitude
			if len > 0.05 then
				part(
					BlobmasParts.Block,
					Vector3.new(0.08, 0.08, len),
					CFrame.lookAt((p0 + p1) / 2, p1),
					Color3.fromRGB(40, 40, 45)
				)
			end
		end
	end

	-- Welcome arch facing the plaza
	local archBase = CFrame.new(center + toPlaza * 43.5)
	archBase = CFrame.lookAt(archBase.Position, center) * CFrame.new(0, 0, 0)
	part(BlobmasParts.Block, Vector3.new(1.2, 7.5, 1.2), archBase * CFrame.new(-5, 3.75, 0), TIMBER)
	part(BlobmasParts.Block, Vector3.new(1.2, 7.5, 1.2), archBase * CFrame.new(5, 3.75, 0), TIMBER)
	part(BlobmasParts.Block, Vector3.new(11, 1.2, 1.4), archBase * CFrame.new(0, 7.5, 0), RED)
	for j = 0, 10 do
		bulb(archBase * CFrame.new(-5 + j, 6.2, 0), pick(rng, BULBS), 0.55, true)
	end
	local signAnchor = part(BlobmasParts.Block, Vector3.one, archBase * CFrame.new(0, 8.6, 0), RED)
	signAnchor.Transparency = 1
	local signGui = Instance.new("BillboardGui")
	signGui.Size = UDim2.fromScale(14, 3.2)
	signGui.LightInfluence = 0
	signGui.MaxDistance = 120
	signGui.Parent = signAnchor
	local signLabel = Instance.new("TextLabel")
	signLabel.Size = UDim2.fromScale(1, 1)
	signLabel.BackgroundTransparency = 1
	signLabel.Text = "Blobmas Village"
	signLabel.TextScaled = true
	signLabel.Font = Enum.Font.FredokaOne
	signLabel.TextColor3 = GOLD
	signLabel.TextStrokeColor3 = RED
	signLabel.TextStrokeTransparency = 0
	signLabel.Parent = signGui
	AdventBoard.mount(villageFolder, archBase)

	local total = 0
	for _, d in villageFolder:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
		end
	end
	local lifeParts: VillageLifeParts = {
		center = center,
		villageFolder = villageFolder,
		bulbs = bulbs,
		chimneySmokes = chimneySmokes,
		pondIce = pondIce,
		pondCenter = pondCenter,
		firePit = (origin * CFrame.new(6, 0, 22)).Position,
		tree = center,
		doors = doors,
	}
	return total, lifeParts
end

return ChristmasVillage
