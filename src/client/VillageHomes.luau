--!strict
-- Walk-in village: in each free gap between plot lanes, a shop (coffee, bakery, toys, books,
-- sweets) and a home. They have open doorways, a lit room and furniture inside. Cosmetic and
-- built on each client like WinterScenes; walls, floors, counters and big furniture collide.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)
local VillageInteriors = require(script.Parent.VillageInteriors)

local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT = BlobmasParts.UPRIGHT
local SNOW, WHITE, RED, GOLD =
	BlobmasParts.SNOW, BlobmasParts.WHITE, BlobmasParts.RED, BlobmasParts.GOLD
local PINE, GINGER, ORANGE, COAL, BULBS =
	BlobmasParts.PINE,
	BlobmasParts.GINGER,
	BlobmasParts.ORANGE,
	BlobmasParts.COAL,
	BlobmasParts.BULBS

local WOOD = Color3.fromRGB(120, 82, 52)
local WOOD_DARK = Color3.fromRGB(82, 54, 36)
local FLOOR = Color3.fromRGB(160, 115, 75)
local STONE = Color3.fromRGB(128, 124, 130)
local CEILING = Color3.fromRGB(250, 240, 225)
local WINDOW = Color3.fromRGB(255, 200, 110)
local STEEL = Color3.fromRGB(180, 185, 195)
local SOFA = Color3.fromRGB(140, 90, 170)
local ROOFS =
	{ Color3.fromRGB(150, 60, 55), Color3.fromRGB(70, 90, 140), Color3.fromRGB(70, 110, 80) }

local W, D, H, T = VillageHomesLayout.WIDTH, VillageHomesLayout.DEPTH, 11, VillageHomesLayout.WALL
local HW, HD = W / 2, D / 2
local F = VillageHomesLayout.FLOOR
local DOOR_W, DOOR_H = VillageHomesLayout.DOOR_WIDTH, VillageHomesLayout.DOOR_HEIGHT
local HX = VillageHomesLayout.HEARTH_X
local STOOL_OFFSET, STOOL_HEIGHT = VillageHomesLayout.STOOL_OFFSET, VillageHomesLayout.STOOL_HEIGHT
local SOFA_X, SOFA_Z, SOFA_H =
	VillageHomesLayout.SOFA_X, VillageHomesLayout.SOFA_Z, VillageHomesLayout.SOFA_HEIGHT
local PITCH = math.rad(30)

-- Wall color, sign text and shelf item per building kind.
local KINDS: { [string]: { wall: Color3, sign: string, item: string, awning: Color3? } } = {
	Coffee = {
		wall = Color3.fromRGB(196, 160, 120),
		sign = "Blob Beans Coffee",
		item = "jar",
		awning = RED,
	},
	Bakery = {
		wall = Color3.fromRGB(240, 190, 200),
		sign = "Sugar Loaf Bakery",
		item = "bread",
		awning = Color3.fromRGB(255, 120, 165),
	},
	Toys = {
		wall = Color3.fromRGB(150, 190, 240),
		sign = "Squishy Toys",
		item = "toy",
		awning = Color3.fromRGB(70, 140, 235),
	},
	Books = {
		wall = Color3.fromRGB(160, 200, 150),
		sign = "Cozy Corner Books",
		item = "book",
		awning = Color3.fromRGB(40, 140, 85),
	},
	Sweets = {
		wall = Color3.fromRGB(170, 230, 210),
		sign = "Gumdrop Sweets",
		item = "jar",
		awning = Color3.fromRGB(255, 130, 60),
	},
	Home = { wall = Color3.fromRGB(242, 230, 208), sign = "", item = "book" },
}
local AWNING_STRIPES = 7 -- alternating colour / white, across AWNING_WIDTH
local AWNING_WIDTH = 14
local AWNING_REACH = 3.2 -- how far the awning juts out from the front wall
local AWNING_TILT = math.rad(20)

local VillageHomes = {}
VillageHomes.covers = VillageHomesLayout.covers

local function label(board: Part, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence = Enum.NormalId.Front, 0
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	l.Text, l.Font, l.TextScaled, l.TextColor3 = text, Enum.Font.FredokaOne, true, color
	l.Parent = gui
	gui.Parent = board
end

local function build(
	model: Model,
	slot: VillageHomesLayout.Slot,
	rng: Random,
	baseY: number,
	skirt: number,
	stepDrop: number
)
	local B = BlobmasParts.makeBuilder(model)
	local base = slot.base + Vector3.new(0, baseY, 0)
	local kind = KINDS[slot.kind] or KINDS.Home
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local function box(
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material?,
		solid: boolean?
	): Part
		local p = B.part(Block, size, cf, color, mat)
		p.CanCollide = solid == true
		return p
	end
	local function round(
		x: number,
		z: number,
		y: number,
		h: number,
		w: number,
		color: Color3,
		solid: boolean?
	)
		B.disc(at(x, F, z), y, h, w, color).CanCollide = solid == true
	end

	-- Shell: floor, walls with a doorway, warm windows, ceiling light, doorstep.
	box(Vector3.new(W, 1, D), at(0, 0.5, 0), STONE, Enum.Material.Slate, true)
	if skirt > 0 then
		box(Vector3.new(W, skirt, D), at(0, -skirt / 2, 0), STONE, Enum.Material.Slate, true)
	end
	box(Vector3.new(W - 2 * T, 0.1, D - 2 * T), at(0, F + 0.05, 0), FLOOR, Enum.Material.WoodPlanks)
	box(Vector3.new(W, H, T), at(0, F + H / 2, HD - T / 2), kind.wall, nil, true)
	local side = (W - DOOR_W) / 2
	for _, s in { -1, 1 } do
		box(Vector3.new(T, H, D), at(s * (HW - T / 2), F + H / 2, 0), kind.wall, nil, true)
		box(
			Vector3.new(side, H, T),
			at(s * (DOOR_W + side) / 2, F + H / 2, -HD + T / 2),
			kind.wall,
			nil,
			true
		)
		box(
			Vector3.new(0.6, DOOR_H, T + 0.3),
			at(s * (DOOR_W / 2 + 0.3), F + DOOR_H / 2, -HD + T / 2),
			WOOD_DARK
		)
		box(
			Vector3.new(3.6, 3.2, T + 0.2),
			at(s * 7, F + 5, -HD + T / 2),
			WINDOW,
			Enum.Material.Neon
		)
		box(
			Vector3.new(T + 0.2, 3.2, 3.6),
			at(s * (HW - T / 2), F + 5, 0),
			WINDOW,
			Enum.Material.Neon
		)
		B.bulb(at(s * 4.3, F + 6.5, -HD - 0.4), GOLD, 0.8)
	end
	box(
		Vector3.new(DOOR_W, H - DOOR_H, T),
		at(0, F + DOOR_H + (H - DOOR_H) / 2, -HD + T / 2),
		kind.wall,
		nil,
		true
	)
	-- The doorstep reaches down to the ground in front of the door when it slopes away.
	-- shortcut: a drop over ~1.5 studs is too tall to walk up; add steps if the map gets hills.
	box(
		Vector3.new(DOOR_W + 2, 0.5 + stepDrop, 3),
		at(0, 0.25 - stepDrop / 2, -HD - 1.5),
		STONE,
		Enum.Material.Slate,
		true
	)
	box(Vector3.new(W, 0.5, D), at(0, F + H + 0.25, 0), CEILING)
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = WINDOW, 1.6, 24
	light.Parent = B.bulb(at(0, F + H - 0.6, 0), WINDOW, 1)

	-- Gabled roof with snow; wedges close the gable ends.
	local top, half = F + H + 0.5, HD + 1
	local rise = half * math.tan(PITCH)
	local roof = ROOFS[rng:NextInteger(1, #ROOFS)]
	for _, s in { -1, 1 } do
		local slope = at(0, top + rise / 2, s * half / 2) * CFrame.Angles(s * PITCH, 0, 0)
		local len = half / math.cos(PITCH)
		box(Vector3.new(W + 2, 0.6, len), slope, roof)
		box(Vector3.new(W + 2, 0.35, len), slope * CFrame.new(0, 0.45, 0), SNOW, Enum.Material.Snow)
		-- Gable end, cut at the wall plane: a strip up to the roof line at the wall, then wedges
		-- whose slope runs along the roof panel's center line (no slit, no fin under the eave).
		local eave = (half - HD) * math.tan(PITCH)
		box(Vector3.new(T, eave, D), at(s * (HW - T / 2), top + eave / 2, 0), kind.wall)
		for _, z in { -1, 1 } do
			local wedge = Instance.new("WedgePart")
			wedge.Anchored, wedge.CanCollide, wedge.CanQuery, wedge.CanTouch =
				true, false, false, false
			wedge.Size = Vector3.new(T, rise - eave, HD)
			wedge.CFrame = at(s * (HW - T / 2), top + eave + wedge.Size.Y / 2, z * HD / 2)
				* CFrame.Angles(0, if z > 0 then math.pi else 0, 0)
			wedge.Color = kind.wall
			wedge.Parent = model
		end
	end

	-- Striped awning over the doorway, just under the sign; a gold trim bar edges the front.
	if kind.awning then
		local stripeW = AWNING_WIDTH / AWNING_STRIPES
		local slope = CFrame.Angles(-AWNING_TILT, 0, 0)
		local reach = AWNING_REACH * math.cos(AWNING_TILT)
		for i = 0, AWNING_STRIPES - 1 do
			local x = -AWNING_WIDTH / 2 + stripeW * (i + 0.5)
			box(
				Vector3.new(stripeW, 0.3, AWNING_REACH),
				at(x, F + DOOR_H + 0.1 - reach * math.tan(AWNING_TILT) / 2, -HD - reach / 2) * slope,
				if i % 2 == 0 then kind.awning else WHITE
			)
		end
		box(
			Vector3.new(AWNING_WIDTH, 0.4, 0.3),
			at(0, F + DOOR_H + 0.1 - reach * math.tan(AWNING_TILT), -HD - reach),
			GOLD
		)
	end

	-- Sign over the door (shops) or a wreath and chimney (homes).
	if kind.sign ~= "" then
		label(
			box(Vector3.new(12, 2.4, 0.4), at(0, F + DOOR_H + 1.5, -HD - 0.25), WOOD_DARK),
			kind.sign,
			GOLD
		)
	else
		B.part(
			Cylinder,
			Vector3.new(0.3, 1.8, 1.8),
			at(0, F + DOOR_H + 1.5, -HD - 0.2) * CFrame.Angles(0, math.rad(90), 0),
			PINE
		)
		B.bulb(at(0, F + DOOR_H + 0.9, -HD - 0.4), RED, 0.5)
		box(Vector3.new(1.6, 5, 1.6), at(HW - 4, top + 3.5, 4), STONE, Enum.Material.Brick)
	end

	-- Furniture helpers (x, z are room coordinates; the door is at -Z).
	local function counter(x: number, z: number, len: number)
		box(Vector3.new(len, 3.4, 2.2), at(x, F + 1.7, z), WOOD, Enum.Material.Wood, true)
		box(
			Vector3.new(len + 0.4, 0.3, VillageHomesLayout.COUNTER_DEPTH),
			at(x, F + 3.55, z),
			WOOD_DARK
		)
	end
	local function tableSet(x: number, z: number)
		round(x, z, 0, 2.6, 0.5, WOOD_DARK)
		round(x, z, 2.6, 0.3, 3.4, WOOD, true)
		for _, s in { -1, 1 } do
			round(x + s * STOOL_OFFSET, z, 0, STOOL_HEIGHT, 1.4, RED)
		end
		round(x + 0.6, z, 2.9, 0.6, 0.6, WHITE)
	end
	local function shelfItem(cf: CFrame)
		local item, color = kind.item, BlobmasParts.pick(rng, BULBS)
		if item == "book" then
			local h = rng:NextNumber(1, 1.5)
			box(Vector3.new(0.8, h, 0.35), cf * CFrame.new(0, h / 2, 0), color)
		elseif item == "bread" then
			B.part(Ball, Vector3.new(0.8, 0.6, 1), cf * CFrame.new(0, 0.3, 0), GINGER)
		elseif item == "toy" and rng:NextNumber() < 0.5 then
			B.part(Ball, Vector3.one * 0.9, cf * CFrame.new(0, 0.45, 0), color)
		elseif item == "toy" then
			box(Vector3.new(0.8, 0.8, 0.8), cf * CFrame.new(0, 0.4, 0), color)
		else
			local jar = B.part(
				Cylinder,
				Vector3.new(1.1, 0.8, 0.8),
				cf * CFrame.new(0, 0.55, 0) * UPRIGHT,
				WHITE,
				Enum.Material.Glass
			)
			jar.Transparency = 0.5
			B.bulb(cf * CFrame.new(0, 0.45, 0), color, 0.6)
		end
	end
	-- A shelf standing on the floor; its local Z runs along its length, items face local -X.
	local function shelf(cf: CFrame, len: number)
		box(
			Vector3.new(1.2, 7, len),
			cf * CFrame.new(0, 3.5, 0),
			WOOD_DARK,
			Enum.Material.Wood,
			true
		)
		for _, y in { 2.2, 4.4, 6.6 } do
			for z = -len / 2 + 0.7, len / 2 - 0.7, 1.1 do
				shelfItem(cf * CFrame.new(-0.7, y, z))
			end
		end
	end
	local function sideShelves(len: number)
		for _, s in { -1, 1 } do
			shelf(
				at(s * (HW - T - 0.7), F, 1) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0),
				len
			)
		end
	end

	-- Inside: what makes each building different.
	local name = slot.kind
	local counterAt = VillageHomesLayout.COUNTERS[name]
	if counterAt then
		counter(counterAt[1], counterAt[2], counterAt[3])
	end
	if name == "Coffee" then
		box(Vector3.new(2.2, 2, 1.4), at(-3.5, F + 4.7, 4.5), STEEL, Enum.Material.Metal)
		B.bulb(at(-3.5, F + 5, 3.75), RED, 0.4)
		B.part(Ball, Vector3.new(1.8, 1.4, 1.8), at(3.5, F + 4.4, 4.5), WHITE, Enum.Material.Glass).Transparency =
			0.5
		label(
			box(Vector3.new(9, 3.2, 0.3), at(0, F + 7.5, HD - T - 0.2), COAL),
			"COFFEE • COCOA • TEA",
			WHITE
		)
		for _, x in { -6.5, 6.5 } do
			round(x * 1.43, -7.4, 0, 1.4, 1.6, GINGER)
			B.part(Ball, Vector3.new(2.2, 2.6, 2.2), at(x * 1.43, F + 2.6, -7.4), PINE)
		end
	elseif name == "Bakery" or name == "Sweets" then
		sideShelves(10)
		if name == "Bakery" then
			box(
				Vector3.new(4, 4.5, 2),
				at(7, F + 2.25, HD - T - 1),
				STONE,
				Enum.Material.Brick,
				true
			)
			box(Vector3.new(2.4, 1.4, 0.2), at(7, F + 2, HD - T - 2.05), ORANGE, Enum.Material.Neon)
			round(0, 4.5, 3.7, 1.2, 2.4, Color3.fromRGB(255, 190, 210))
			B.bulb(at(0, F + 5.2, 4.5), RED, 0.6)
		else
			round(6, 4.8, 0, 5, 0.4, WHITE)
			B.part(
				Cylinder,
				Vector3.new(0.4, 2.6, 2.6),
				at(6, F + 6, 4.8) * CFrame.Angles(0, math.rad(90), 0),
				RED
			)
		end
	elseif name == "Toys" then
		sideShelves(12)
		B.part(Ball, Vector3.new(3.2, 3, 3.2), at(4.5, F + 1.5, 2), Color3.fromRGB(120, 220, 120))
		for _, x in { 3.9, 5.1 } do
			B.bulb(at(x, F + 2.2, 0.45), COAL, 0.45)
		end
		for i = 0, 3 do
			box(Vector3.new(1.6, 1.4, 1.2), at(-5 + i * 1.9, F + 0.9, -3), BULBS[i % #BULBS + 1])
		end
	elseif name == "Books" then
		sideShelves(14)
		-- -90° turns the shelf's item side (local -X) toward the door.
		shelf(at(0, F, HD - T - 0.7) * CFrame.Angles(0, math.rad(-90), 0), 10)
		round(-4.5, 4, 0, 3.2, 0.4, WOOD_DARK)
		B.part(Ball, Vector3.one * 2, at(-4.5, F + 4.2, 4), Color3.fromRGB(80, 160, 230))
	else
		box(Vector3.new(8, 0.1, 6), at(2, F + 0.1, -1), RED, Enum.Material.Fabric)
		box(Vector3.new(5, 1.4, 7), at(-6.8, F + 0.7, 4.6), WOOD, Enum.Material.Wood, true)
		box(Vector3.new(4.6, 0.8, 6.6), at(-6.8, F + 1.8, 4.6), WHITE, Enum.Material.Fabric)
		box(
			Vector3.new(4.7, 0.3, 4.5),
			at(-6.8, F + 2.3, 3.5),
			Color3.fromRGB(80, 120, 200),
			Enum.Material.Fabric
		)
		box(Vector3.new(3, 0.6, 1.4), at(-6.8, F + 2.4, 7.1), WHITE, Enum.Material.Fabric)
		box(Vector3.new(5, 5, 1.6), at(HX, F + 2.5, HD - T - 0.8), STONE, Enum.Material.Brick, true)
		box(Vector3.new(2.6, 2, 0.2), at(HX, F + 1.3, HD - T - 1.65), COAL)
		B.bulb(at(HX, F + 1, HD - T - 1.9), ORANGE, 1.2)
		VillageInteriors.addHearth(model, base)
		box(
			Vector3.new(6, SOFA_H, 2.4),
			at(SOFA_X, F + SOFA_H / 2, SOFA_Z),
			SOFA,
			Enum.Material.Fabric,
			true
		)
		box(Vector3.new(6, 2.2, 0.6), at(SOFA_X, F + 1.8, SOFA_Z - 1.2), SOFA, Enum.Material.Fabric)
		for i, y in { 1.2, 2.6, 3.8 } do
			B.part(Ball, Vector3.one * (3.2 - i * 0.8), at(-8.6, F + y, -6.8), PINE)
		end
		B.bulb(at(-8.6, F + 4.8, -6.8), GOLD, 0.6)
	end
	for _, spot in VillageHomesLayout.TABLES[name] or {} do
		tableSet(spot[1], spot[2])
	end
	VillageInteriors.addDoor(model, base)
end

-- `ground` is the map's ground part; with Terrain it is all a building may stand on.
function VillageHomes.build(decorFolder: Folder, ground: Instance?)
	local folder = Instance.new("Folder")
	folder.Name = "VillageHomes"
	folder.Parent = decorFolder
	local rng = Random.new(Config.Season.Scenes.Homes.Seed)
	local surfaces: { Instance } = { workspace.Terrain }
	if ground then
		table.insert(surfaces, ground)
	end
	for i, slot in VillageHomesLayout.slots() do
		local points = VillageHomesLayout.corners(slot)
		table.insert(points, slot.base.Position)
		local baseY, skirt = GroundSnap.fit(GroundSnap.sample(points, surfaces))
		-- The doorstep's four corners; its lowest hit sets how far the step reaches down.
		local stepPoints: { Vector3 } = {}
		for _, x in { -(DOOR_W + 2) / 2, (DOOR_W + 2) / 2 } do
			for _, z in { -HD, -HD - 3 } do
				table.insert(stepPoints, (slot.base * CFrame.new(x, 0, z)).Position)
			end
		end
		local stepHits = GroundSnap.sample(stepPoints, surfaces)
		local stepDrop = if #stepHits > 0
			then math.max(0, baseY - math.min(table.unpack(stepHits)))
			else 0
		local model = Instance.new("Model")
		model.Name = slot.kind
		model.Parent = folder
		build(model, slot, rng, baseY, skirt, stepDrop)
		VillageHomesLayout.setLift(i, baseY)
		CollectionService:AddTag(model, "VillageBuilding")
		task.wait()
	end
end

return VillageHomes
