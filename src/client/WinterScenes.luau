--!strict
-- Winter scenes (issue #178 part 2): a frozen skating lake with an arched bridge, docks,
-- lanterns, snowmen and an ice sculpture, and a cobblestone market lane with timber-frame
-- houses, striped stalls, string lights and a big lit tree. Cosmetic and built on each
-- client; only the ice, bridge, house and stall bodies collide so players can't walk through.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobmasParts = require(script.Parent.BlobmasParts)
local WishLanternMath = require(ReplicatedStorage.Shared.WishLanternMath)

local SCENES = Config.Season.Scenes
local WISH = Config.Season.WishDock
local VILLAGE = Config.Season.Village

local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT = BlobmasParts.UPRIGHT
local SNOW, WHITE, RED, GOLD =
	BlobmasParts.SNOW, BlobmasParts.WHITE, BlobmasParts.RED, BlobmasParts.GOLD
local PINE, PINE_DARK, TRUNK = BlobmasParts.PINE, BlobmasParts.PINE_DARK, BlobmasParts.TRUNK
local ORANGE, COAL, BULBS = BlobmasParts.ORANGE, BlobmasParts.COAL, BlobmasParts.BULBS

local ICE_BLUE = Color3.fromRGB(170, 215, 240)
local WOOD = Color3.fromRGB(120, 82, 52)
local WOOD_DARK = Color3.fromRGB(82, 54, 36)
local PLASTER = Color3.fromRGB(242, 230, 208)
local STONE = Color3.fromRGB(128, 124, 130)
local COBBLE = Color3.fromRGB(150, 140, 135)
local WINDOW = Color3.fromRGB(255, 200, 110)
local ROOFS =
	{ Color3.fromRGB(150, 60, 55), Color3.fromRGB(70, 90, 140), Color3.fromRGB(70, 110, 80) }
local MAX_LIGHTS = 8 -- per scene

local WinterScenes = {}

type Kit = {
	part: (Enum.PartType, Vector3, CFrame, Color3, Enum.Material?) -> Part,
	disc: (CFrame, number, number, number, Color3, Enum.Material?) -> Part,
	bulb: (CFrame, Color3, number) -> Part,
	solid: (Part) -> Part,
	lamp: (CFrame, number) -> (),
}

local function makeKit(folder: Folder): Kit
	local B = BlobmasParts.makeBuilder(folder)
	local lights = 0
	local function solid(p: Part): Part
		p.CanCollide = true
		return p
	end
	-- A dark post with a warm glowing lantern; the first MAX_LIGHTS also cast light.
	local function lamp(base: CFrame, height: number)
		B.part(
			Cylinder,
			Vector3.new(height, 0.5, 0.5),
			base * CFrame.new(0, height / 2, 0) * UPRIGHT,
			WOOD_DARK
		)
		B.part(Block, Vector3.new(1.3, 1.5, 1.3), base * CFrame.new(0, height + 0.4, 0), COAL)
		local glow = B.bulb(base * CFrame.new(0, height + 0.4, 0), WINDOW, 1.1)
		if lights < MAX_LIGHTS then
			lights += 1
			local light = Instance.new("PointLight")
			light.Color, light.Brightness, light.Range = WINDOW, 1.4, 16
			light.Parent = glow
		end
	end
	return { part = B.part, disc = B.disc, bulb = B.bulb, solid = solid, lamp = lamp }
end

local function snowman(K: Kit, base: CFrame, scale: number)
	K.part(
		Ball,
		Vector3.one * 3.4 * scale,
		base * CFrame.new(0, 1.5 * scale, 0),
		WHITE,
		Enum.Material.Snow
	)
	K.part(
		Ball,
		Vector3.one * 2.5 * scale,
		base * CFrame.new(0, 3.9 * scale, 0),
		WHITE,
		Enum.Material.Snow
	)
	K.part(
		Ball,
		Vector3.one * 1.8 * scale,
		base * CFrame.new(0, 5.7 * scale, 0),
		WHITE,
		Enum.Material.Snow
	)
	K.disc(base, 4.8 * scale, 0.35 * scale, 2.2 * scale, RED)
	for _, side in { -0.35, 0.35 } do
		K.part(
			Ball,
			Vector3.one * 0.25 * scale,
			base * CFrame.new(side * scale, 5.95 * scale, -0.8 * scale),
			COAL
		)
	end
	K.part(
		Cylinder,
		Vector3.new(0.9 * scale, 0.25 * scale, 0.25 * scale),
		base * CFrame.new(0, 5.65 * scale, -1.2 * scale) * CFrame.Angles(0, math.rad(90), 0),
		ORANGE
	)
end

local function bridge(K: Kit, base: CFrame, length: number, rise: number)
	local segments = 10
	local function point(t: number): Vector3
		return Vector3.new(-length / 2 + length * t, 0.3 + rise * math.sin(math.pi * t), 0)
	end
	for i = 0, segments - 1 do
		local a, b = point(i / segments), point((i + 1) / segments)
		local mid, run = (a + b) / 2, b - a
		local slope = CFrame.Angles(0, 0, math.atan2(run.Y, run.X))
		K.solid(
			K.part(
				Block,
				Vector3.new(run.Magnitude + 0.15, 0.45, 5),
				base * CFrame.new(mid) * slope,
				WOOD
			)
		)
		-- Solid timber fill under the deck, so skaters bump into it instead of wedging under.
		local fill = mid.Y - 0.5
		if fill > 0 then
			K.solid(
				K.part(
					Block,
					Vector3.new(run.X, fill, 4.6),
					base * CFrame.new(mid.X, fill / 2, 0),
					WOOD_DARK
				)
			)
		end
		for _, side in { -2.4, 2.4 } do
			local rail = base * CFrame.new(mid + Vector3.new(0, 2.6, side)) * slope
			K.solid(K.part(Block, Vector3.new(run.Magnitude + 0.1, 0.3, 0.3), rail, WOOD_DARK))
			K.part(
				Block,
				Vector3.new(run.Magnitude, 0.2, 0.32),
				rail * CFrame.new(0, 0.2, 0),
				SNOW,
				Enum.Material.Snow
			)
			if i % 2 == 0 then
				K.part(
					Block,
					Vector3.new(0.4, 2.6, 0.4),
					base * CFrame.new(a + Vector3.new(0, 1.3, side)),
					WOOD_DARK
				)
			end
		end
	end
	for _, x in { -length / 2 - 1.5, length / 2 + 1.5 } do
		for _, side in { -3, 3 } do
			K.lamp(base * CFrame.new(x, 0, side), 6)
		end
	end
end

local function dock(K: Kit, base: CFrame, length: number)
	K.solid(
		K.part(Block, Vector3.new(4, 0.45, length), base * CFrame.new(0, 0.85, -length / 2), WOOD)
	)
	for _, x in { -1.8, 1.8 } do
		for _, z in { -0.5, -length / 2, -length + 0.5 } do
			K.part(
				Cylinder,
				Vector3.new(2.2, 0.6, 0.6),
				base * CFrame.new(x, 0.8, z) * UPRIGHT,
				WOOD_DARK
			)
		end
	end
	K.lamp(base * CFrame.new(1.8, 0.8, -length + 0.5), 5)
end

local function iceSculpture(K: Kit, base: CFrame)
	K.part(Block, Vector3.new(5, 1.4, 5), base * CFrame.new(0, 0.7, 0), SNOW, Enum.Material.Snow)
	local blob = K.part(
		Ball,
		Vector3.new(4.6, 3.8, 4.6),
		base * CFrame.new(0, 3.3, 0),
		ICE_BLUE,
		Enum.Material.Glass
	)
	blob.Transparency = 0.25
	local top = K.part(
		Ball,
		Vector3.new(2.2, 1.8, 2.2),
		base * CFrame.new(0.4, 5.6, 0),
		ICE_BLUE,
		Enum.Material.Glass
	)
	top.Transparency = 0.25
	for _, side in { -0.8, 0.8 } do
		K.part(
			Ball,
			Vector3.one * 0.5,
			base * CFrame.new(side, 3.8, -2.1),
			WHITE,
			Enum.Material.Neon
		)
	end
end

local function buildLake(K: Kit)
	local cfg = SCENES.Lake
	local base = CFrame.new(cfg.Center)
	local r = cfg.Radius
	local lobe = CFrame.new(r * 0.55, 0, r * 0.35)
	local friction = PhysicalProperties.new(
		VILLAGE.PondFriction,
		VILLAGE.PondFriction,
		0.2,
		VILLAGE.PondFrictionWeight,
		VILLAGE.PondFrictionWeight
	)
	-- The lobe's ice sits a hair lower so the overlapping tops don't flicker.
	for _, shape in
		{ { cf = base, w = r * 2, h = 0.4 }, { cf = base * lobe, w = r * 1.2, h = 0.38 } }
	do
		K.disc(shape.cf, 0.02, 0.3, shape.w + 8, SNOW, Enum.Material.Snow)
		K.disc(shape.cf, 0.05, shape.h, shape.w, ICE_BLUE, Enum.Material.Ice)
		-- Collision sheet flush with the ground, like the village pond; the ice above is visual.
		local sheet = K.solid(
			K.part(
				Cylinder,
				Vector3.new(0.05, shape.w, shape.w),
				shape.cf * CFrame.new(0, 0.025, 0) * UPRIGHT,
				ICE_BLUE,
				Enum.Material.Ice
			)
		)
		sheet.CustomPhysicalProperties = friction
	end
	bridge(K, base * CFrame.new(0, 0, -r * 0.2), r * 2 + 6, 3.2)
	-- Angles are hand-placed around the main shore: the lobe covers about -10..70 degrees,
	-- the bridge ends sit near 0 and 190, and the ice sculpture near 128.
	-- The first dock holds the wish lantern basket (WishDock.luau), so its numbers live in Config.
	for _, angle in { WISH.DockAngle, 255 } do
		dock(K, WishLanternMath.dockCFrame(cfg.Center, r, angle, WISH.ShoreGap), WISH.DockLength)
	end
	for _, angle in { 95, 110, 175, 215, 290, 325 } do
		local a = math.rad(angle)
		K.lamp(base * CFrame.new(math.cos(a) * (r + 3.5), 0, math.sin(a) * (r + 3.5)), 6)
	end
	iceSculpture(K, base * CFrame.new(-r * 0.75, 0, r * 0.95))
	local rng = Random.new(cfg.Seed)
	for _, angle in { 75, 160, 310 } do
		local a = math.rad(angle)
		local at = (base * CFrame.new(math.cos(a) * (r + 6), 0, math.sin(a) * (r + 6))).Position
		snowman(K, CFrame.lookAt(at, cfg.Center), rng:NextNumber(0.9, 1.2))
	end
end

local function houseFront(K: Kit, base: CFrame, front: number)
	for _, z in { -4.8, 0, 4.8 } do
		K.part(Block, Vector3.new(0.3, 8, 0.5), base * CFrame.new(front, 6, z), WOOD_DARK)
	end
	for _, y in { 2.1, 6, 9.8 } do
		K.part(Block, Vector3.new(0.3, 0.5, 10), base * CFrame.new(front, y, 0), WOOD_DARK)
	end
	for _, z in { -2.4, 2.4 } do
		local brace = math.rad(if z < 0 then 40 else -40)
		K.part(
			Block,
			Vector3.new(0.3, 4.4, 0.4),
			base * CFrame.new(front, 8, z) * CFrame.Angles(brace, 0, 0),
			WOOD_DARK
		)
		K.part(
			Block,
			Vector3.new(0.3, 1.8, 1.6),
			base * CFrame.new(front - 0.05, 4.1, z),
			WINDOW,
			Enum.Material.Neon
		)
	end
	K.part(Block, Vector3.new(0.3, 3.6, 2.2), base * CFrame.new(front - 0.05, 1.8, 0), RED)
	-- A wreath over the door and a garland of bulbs under the eaves.
	K.part(Cylinder, Vector3.new(0.3, 1.6, 1.6), base * CFrame.new(front - 0.25, 4.3, 0), PINE_DARK)
	K.bulb(base * CFrame.new(front - 0.45, 3.8, 0), RED, 0.5)
	K.part(
		Cylinder,
		Vector3.new(10.4, 0.6, 0.6),
		base * CFrame.new(front - 0.3, 10.1, 0) * CFrame.Angles(0, math.rad(90), 0),
		PINE
	)
	for i = 0, 6 do
		K.bulb(base * CFrame.new(front - 0.6, 9.8, -4.5 + i * 1.5), BULBS[i % #BULBS + 1], 0.45)
	end
end

-- A timber-frame house. base faces the street along -X; the gable ridge runs along Z.
local function house(K: Kit, base: CFrame, roof: Color3)
	K.solid(
		K.part(
			Block,
			Vector3.new(8.4, 2, 10.4),
			base * CFrame.new(0, 1, 0),
			STONE,
			Enum.Material.Slate
		)
	)
	K.solid(K.part(Block, Vector3.new(8, 8, 10), base * CFrame.new(0, 6, 0), PLASTER))
	houseFront(K, base, -4.05)
	for _, side in { -1, 1 } do
		local slope = base
			* CFrame.new(1.9 * side, 11.6, 0)
			* CFrame.Angles(0, 0, math.rad(-36) * side)
		K.part(Block, Vector3.new(6.2, 0.5, 11.2), slope, roof)
		K.part(
			Block,
			Vector3.new(6.2, 0.35, 11.2),
			slope * CFrame.new(0, 0.4, 0),
			SNOW,
			Enum.Material.Snow
		)
	end
	K.part(
		Block,
		Vector3.new(1.4, 4, 1.4),
		base * CFrame.new(1.5, 12.5, 3),
		STONE,
		Enum.Material.Brick
	)
	K.part(
		Block,
		Vector3.new(1.6, 0.4, 1.6),
		base * CFrame.new(1.5, 14.6, 3),
		SNOW,
		Enum.Material.Snow
	)
end

-- A striped market stall. base faces the street along +X.
local function stall(K: Kit, base: CFrame, rng: Random)
	K.solid(K.part(Block, Vector3.new(3, 2.8, 6), base * CFrame.new(0, 1.4, 0), WOOD))
	for _, x in { -1.3, 1.3 } do
		for _, z in { -2.8, 2.8 } do
			K.part(Block, Vector3.new(0.4, 5.6, 0.4), base * CFrame.new(x, 2.8, z), WOOD_DARK)
		end
	end
	local stripe = if rng:NextNumber() < 0.5 then RED else Color3.fromRGB(70, 150, 90)
	for i = 0, 5 do
		local awning = base
			* CFrame.new(0.5, 6, -2.75 + i * 1.1)
			* CFrame.Angles(0, 0, math.rad(-16))
		K.part(Block, Vector3.new(4.2, 0.3, 1.1), awning, if i % 2 == 0 then stripe else WHITE)
	end
	for i = 0, 4 do
		K.part(
			Ball,
			Vector3.one * 0.8,
			base * CFrame.new(0.6, 3.2, -2 + i),
			BlobmasParts.pick(rng, BULBS)
		)
	end
	K.bulb(base * CFrame.new(1.4, 5.2, 0), WINDOW, 0.7)
end

local function bigTree(K: Kit, base: CFrame, rng: Random)
	K.disc(base, 0, 4, 2.4, TRUNK)
	for tier = 0, 6 do
		local width = 18 - tier * 2.4
		local y = 3 + tier * 3.1
		K.disc(base, y, 3.2, width, if tier % 2 == 0 then PINE else PINE_DARK)
		K.disc(base, y + 2.9, 0.5, width * 0.95, SNOW, Enum.Material.Snow) -- wider than the tier above, so the ledge shows
		for j = 0, 5 do
			local a = (j + tier * 0.5) / 6 * 2 * math.pi
			local at = base * CFrame.new(math.cos(a) * width / 2, y + 0.6, math.sin(a) * width / 2)
			K.bulb(at, BlobmasParts.pick(rng, BULBS), 0.8)
		end
	end
	K.bulb(base * CFrame.new(0, 26.5, 0), GOLD, 2.4)
end

local function stringLights(K: Kit, from: Vector3, to: Vector3, rng: Random)
	local count = 12
	for i = 0, count do
		local t = i / count
		local p = from:Lerp(to, t) - Vector3.new(0, 2.2 * math.sin(math.pi * t), 0)
		K.bulb(CFrame.new(p), BlobmasParts.pick(rng, BULBS), 0.5)
	end
end

local function buildMarket(K: Kit)
	local cfg = SCENES.Market
	local dir = Vector3.new(cfg.Center.X, 0, cfg.Center.Z).Unit
	-- Local +X points away from the plaza; the lane runs along local Z.
	local base = CFrame.new(cfg.Center) * CFrame.Angles(0, math.atan2(-dir.Z, dir.X), 0)
	local half, rng = cfg.Length / 2, Random.new(cfg.Seed)
	K.part(
		Block,
		Vector3.new(12, 0.2, cfg.Length),
		base * CFrame.new(0, 0.1, 0),
		COBBLE,
		Enum.Material.Cobblestone
	)
	for _, x in { -6.5, 6.5 } do
		K.part(
			Block,
			Vector3.new(1.2, 0.5, cfg.Length),
			base * CFrame.new(x, 0.25, 0),
			SNOW,
			Enum.Material.Snow
		)
	end
	local step = cfg.Length / cfg.Houses
	for i = 0, cfg.Houses - 1 do
		local z = -half + step * (i + 0.5)
		house(K, base * CFrame.new(11.5, 0, z), ROOFS[i % #ROOFS + 1])
		local from = (base * CFrame.new(7.4, 10.4, z)).Position
		stringLights(K, from, (base * CFrame.new(-7, 8.9, z + step / 2)).Position, rng)
	end
	for i = 0, cfg.Stalls - 1 do
		stall(K, base * CFrame.new(-10.5, 0, -half + (cfg.Length / cfg.Stalls) * (i + 0.5)), rng)
	end
	for i = 0, cfg.Houses do
		K.lamp(base * CFrame.new(-7, 0, -half + step * i), 7.5) -- on the curb, clear of the stall awnings
	end
	bigTree(K, base * CFrame.new(0, 0, half + 12), rng)
end

-- True inside a scene, so the decor fill never drops a prop on the ice or the street.
function WinterScenes.covers(p: Vector3): boolean
	for _, zone in { SCENES.Lake, SCENES.Market } do
		if Vector3.new(p.X - zone.Center.X, 0, p.Z - zone.Center.Z).Magnitude < zone.SkipRadius then
			return true
		end
	end
	return false
end

function WinterScenes.build(decorFolder: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "WinterScenes"
	folder.Parent = decorFolder
	-- One kit per scene so each gets its own MAX_LIGHTS budget.
	buildLake(makeKit(folder))
	task.wait()
	buildMarket(makeKit(folder))
end

return WinterScenes
