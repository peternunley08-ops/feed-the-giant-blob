--!strict
-- Draws each player's equipped hat on top of their blob and tints their plot pad with
-- their theme. Everything is local visuals built from the replicated Hat and Theme attributes,
-- so every client shows the same thing. Hats follow the blob's size and wobble every frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Hud = require(script.Parent.HudController)

local WardrobeFx = {}

type Add = (shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3) -> Part

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X; this stands it up
local GOLD = Color3.fromRGB(255, 205, 50)

local function ellipsoid(part: Part)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
end

-- Built for a blob 1 stud across, with y = 0 at the top of the blob.
local HATS: { [string]: (add: Add) -> () } = {
	-- The Great Gloop prize (issue #80): a purple band with two fluffy gloop puffs.
	GloopEarmuffs = function(add)
		local purple = Color3.fromRGB(143, 92, 242)
		for index = 0, 6 do
			local angle = index / 6 * math.pi
			add(
				Enum.PartType.Block,
				Vector3.new(0.1, 0.05, 0.08),
				CFrame.new(math.cos(angle) * 0.42, math.sin(angle) * 0.16 - 0.08, 0)
					* CFrame.Angles(0, 0, angle + math.pi / 2),
				purple
			)
		end
		for side = -1, 1, 2 do
			ellipsoid(
				add(
					Enum.PartType.Block,
					Vector3.new(0.18, 0.24, 0.24),
					CFrame.new(side * 0.46, -0.14, 0),
					Color3.fromRGB(190, 160, 255)
				)
			)
		end
	end,
	Sprout = function(add)
		local green = Color3.fromRGB(90, 200, 80)
		add(
			Enum.PartType.Cylinder,
			Vector3.new(0.2, 0.04, 0.04),
			CFrame.new(0, 0.08, 0) * UPRIGHT,
			green
		)
		ellipsoid(
			add(
				Enum.PartType.Block,
				Vector3.new(0.18, 0.04, 0.1),
				CFrame.new(-0.08, 0.18, 0) * CFrame.Angles(0, 0, 0.5),
				green
			)
		)
		ellipsoid(
			add(
				Enum.PartType.Block,
				Vector3.new(0.18, 0.04, 0.1),
				CFrame.new(0.08, 0.18, 0) * CFrame.Angles(0, 0, -0.5),
				green
			)
		)
	end,
	TaskRosette = function(add)
		local mint = Color3.fromRGB(91, 209, 163)
		for _, side in { -1, 1 } do
			add(
				Enum.PartType.Block,
				Vector3.new(0.09, 0.22, 0.04),
				CFrame.new(side * 0.055, 0.09, -0.1) * CFrame.Angles(0, 0, side * 0.25),
				mint
			)
		end
		add(Enum.PartType.Ball, Vector3.new(0.27, 0.27, 0.12), CFrame.new(0, 0.23, -0.11), mint)
		add(Enum.PartType.Ball, Vector3.new(0.11, 0.11, 0.04), CFrame.new(0, 0.23, -0.18), GOLD)
	end,
	StreakStar = function(add)
		for index = 0, 2 do
			local arm = add(
				Enum.PartType.Block,
				Vector3.new(0.34, 0.08, 0.05),
				CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, index * math.pi / 3),
				GOLD
			)
			arm.Material = Enum.Material.Neon
		end
		add(
			Enum.PartType.Cylinder,
			Vector3.new(0.06, 0.03, 0.03),
			CFrame.new(0, 0.03, 0) * UPRIGHT,
			GOLD
		)
	end,
	BuddyCap = function(add)
		local blue = Color3.fromRGB(60, 140, 240)
		ellipsoid(
			add(Enum.PartType.Block, Vector3.new(0.5, 0.26, 0.5), CFrame.new(0, 0.02, 0), blue)
		)
		add(
			Enum.PartType.Block,
			Vector3.new(0.34, 0.03, 0.22),
			CFrame.new(0, -0.01, -0.3),
			Color3.fromRGB(255, 255, 255)
		)
		add(
			Enum.PartType.Ball,
			Vector3.one * 0.07,
			CFrame.new(0, 0.15, 0),
			Color3.fromRGB(255, 220, 60)
		)
	end,
	GlitterBow = function(add)
		local pink = Color3.fromRGB(255, 100, 190)
		ellipsoid(
			add(
				Enum.PartType.Block,
				Vector3.new(0.2, 0.16, 0.08),
				CFrame.new(-0.12, 0.08, 0) * CFrame.Angles(0, 0, 0.3),
				pink
			)
		)
		ellipsoid(
			add(
				Enum.PartType.Block,
				Vector3.new(0.2, 0.16, 0.08),
				CFrame.new(0.12, 0.08, 0) * CFrame.Angles(0, 0, -0.3),
				pink
			)
		)
		local knot = add(
			Enum.PartType.Ball,
			Vector3.one * 0.09,
			CFrame.new(0, 0.08, 0),
			Color3.fromRGB(255, 160, 220)
		)
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 200, 240)
		sparkles.Parent = knot
	end,
	Crown = function(add)
		add(
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 0.42, 0.42),
			CFrame.new(0, 0.03, 0) * UPRIGHT,
			GOLD
		)
		for index = 1, 5 do
			local angle = index / 5 * math.pi * 2
			local spot = Vector3.new(math.cos(angle) * 0.18, 0.13, math.sin(angle) * 0.18)
			add(
				Enum.PartType.Block,
				Vector3.new(0.07, 0.12, 0.07),
				CFrame.new(spot) * CFrame.Angles(0, -angle, math.rad(45)),
				GOLD
			)
			add(
				Enum.PartType.Ball,
				Vector3.one * 0.05,
				CFrame.new(spot + Vector3.new(0, 0.07, 0)),
				Color3.fromRGB(230, 40, 80)
			)
		end
	end,
	-- Blob Pass Season 1 free & premium top-prize hats (issue #302).
	StarBeret = function(add)
		local indigo = Color3.fromRGB(78, 108, 220)
		ellipsoid(
			add(
				Enum.PartType.Block,
				Vector3.new(0.56, 0.16, 0.56),
				CFrame.new(0.03, 0.08, 0) * CFrame.Angles(0, 0, -0.14),
				indigo
			)
		)
		for index = 0, 2 do
			local arm = add(
				Enum.PartType.Block,
				Vector3.new(0.22, 0.06, 0.05),
				CFrame.new(0.03, 0.18, 0) * CFrame.Angles(0, index * math.pi / 3, 0),
				GOLD
			)
			arm.Material = Enum.Material.Neon
		end
	end,
	FrostCrown = function(add)
		local ice = Color3.fromRGB(130, 224, 255)
		local band = add(
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 0.44, 0.44),
			CFrame.new(0, 0.03, 0) * UPRIGHT,
			ice
		)
		band.Material = Enum.Material.Ice
		for index = 1, 5 do
			local angle = index / 5 * math.pi * 2
			local spot = Vector3.new(math.cos(angle) * 0.19, 0.14, math.sin(angle) * 0.19)
			local tip = add(
				Enum.PartType.Block,
				Vector3.new(0.06, 0.15, 0.06),
				CFrame.new(spot) * CFrame.Angles(0, -angle, math.rad(45)),
				Color3.fromRGB(205, 244, 255)
			)
			tip.Material = Enum.Material.Neon
		end
	end,
	ChefHat = function(add)
		local white = Color3.fromRGB(250, 250, 250)
		add(
			Enum.PartType.Cylinder,
			Vector3.new(0.16, 0.34, 0.34),
			CFrame.new(0, 0.05, 0) * UPRIGHT,
			white
		)
		ellipsoid(
			add(Enum.PartType.Block, Vector3.new(0.46, 0.26, 0.46), CFrame.new(0, 0.22, 0), white)
		)
	end,
	PropellerCap = function(add)
		local stripes = {
			Color3.fromRGB(240, 70, 70),
			Color3.fromRGB(255, 210, 60),
			Color3.fromRGB(70, 160, 240),
		}
		ellipsoid(
			add(
				Enum.PartType.Block,
				Vector3.new(0.46, 0.24, 0.46),
				CFrame.new(0, 0.02, 0),
				stripes[1]
			)
		)
		add(
			Enum.PartType.Cylinder,
			Vector3.new(0.08, 0.03, 0.03),
			CFrame.new(0, 0.17, 0) * UPRIGHT,
			stripes[2]
		)
		local blade = add(
			Enum.PartType.Block,
			Vector3.new(0.5, 0.015, 0.07),
			CFrame.new(0, 0.21, 0),
			stripes[3]
		)
		blade.Name = "Propeller"
	end,
	Flower = function(add)
		local petals = Color3.fromRGB(255, 150, 200)
		for index = 1, 6 do
			local angle = index / 6 * math.pi * 2
			add(
				Enum.PartType.Ball,
				Vector3.one * 0.11,
				CFrame.new(math.cos(angle) * 0.09, 0.08, math.sin(angle) * 0.09),
				petals
			)
		end
		add(
			Enum.PartType.Ball,
			Vector3.one * 0.1,
			CFrame.new(0, 0.09, 0),
			Color3.fromRGB(255, 215, 60)
		)
	end,
	PartyHat = function(add)
		-- A cone from stacked discs, with a pom-pom on top.
		local colors = {
			Color3.fromRGB(255, 90, 160),
			Color3.fromRGB(90, 200, 255),
			Color3.fromRGB(255, 220, 70),
		}
		for index = 0, 5 do
			local width = 0.32 * (1 - index / 6)
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.07, width, width),
				CFrame.new(0, 0.03 + index * 0.065, 0) * UPRIGHT,
				colors[index % 3 + 1]
			)
		end
		add(
			Enum.PartType.Ball,
			Vector3.one * 0.09,
			CFrame.new(0, 0.44, 0),
			Color3.fromRGB(255, 255, 255)
		)
	end,
	ClassicCap = function(add)
		local red = Color3.fromRGB(230, 60, 60)
		ellipsoid(
			add(Enum.PartType.Block, Vector3.new(0.5, 0.26, 0.5), CFrame.new(0, 0.02, 0), red)
		)
		add(Enum.PartType.Block, Vector3.new(0.34, 0.03, 0.22), CFrame.new(0, -0.01, -0.3), red)
		add(
			Enum.PartType.Ball,
			Vector3.one * 0.06,
			CFrame.new(0, 0.15, 0),
			Color3.fromRGB(255, 255, 255)
		)
	end,
	JellyCrown = function(add)
		local jelly = Color3.fromRGB(120, 230, 140)
		local band = add(
			Enum.PartType.Cylinder,
			Vector3.new(0.12, 0.42, 0.42),
			CFrame.new(0, 0.03, 0) * UPRIGHT,
			jelly
		)
		band.Material = Enum.Material.Glass
		band.Transparency = 0.3
		for index = 1, 5 do
			local angle = index / 5 * math.pi * 2
			local drop = add(
				Enum.PartType.Ball,
				Vector3.one * 0.11,
				CFrame.new(math.cos(angle) * 0.18, 0.14, math.sin(angle) * 0.18),
				jelly
			)
			drop.Material = Enum.Material.Glass
			drop.Transparency = 0.25
		end
	end,
	SnowflakeBeanie = function(add)
		local blue = Color3.fromRGB(110, 170, 240)
		local white = Color3.fromRGB(250, 250, 255)
		ellipsoid(
			add(Enum.PartType.Block, Vector3.new(0.5, 0.32, 0.5), CFrame.new(0, 0.05, 0), blue)
		)
		add(
			Enum.PartType.Cylinder,
			Vector3.new(0.08, 0.52, 0.52),
			CFrame.new(0, -0.02, 0) * UPRIGHT,
			white
		)
		add(Enum.PartType.Ball, Vector3.one * 0.12, CFrame.new(0, 0.24, 0), white)
		-- A little six-armed snowflake on the front.
		for index = 0, 2 do
			add(
				Enum.PartType.Block,
				Vector3.new(0.14, 0.02, 0.02),
				CFrame.new(0, 0.08, -0.25) * CFrame.Angles(0, 0, index * math.pi / 3),
				white
			)
		end
	end,
	BubbleHalo = function(add)
		for index = 1, 8 do
			local angle = index / 8 * math.pi * 2
			local bubble = add(
				Enum.PartType.Ball,
				Vector3.one * (if index % 2 == 0 then 0.1 else 0.07),
				CFrame.new(math.cos(angle) * 0.22, 0.22, math.sin(angle) * 0.22),
				Color3.fromRGB(180, 230, 255)
			)
			bubble.Material = Enum.Material.Glass
			bubble.Transparency = 0.4
		end
	end,
	StarryTiara = function(add)
		local purple = Color3.fromRGB(150, 110, 255)
		add(Enum.PartType.Block, Vector3.new(0.4, 0.04, 0.04), CFrame.new(0, 0.03, -0.12), GOLD)
		for index = -1, 1 do
			local tall = if index == 0 then 0.14 else 0.1
			add(
				Enum.PartType.Block,
				Vector3.new(0.02, tall, 0.02),
				CFrame.new(index * 0.13, 0.05 + tall / 2, -0.12),
				GOLD
			)
			local star = add(
				Enum.PartType.Block,
				Vector3.new(0.06, 0.06, 0.02),
				CFrame.new(index * 0.13, 0.05 + tall, -0.12) * CFrame.Angles(0, 0, math.rad(45)),
				purple
			)
			star.Material = Enum.Material.Neon
			if index == 0 then
				local sparkles = Instance.new("Sparkles")
				sparkles.SparkleColor = purple
				sparkles.Parent = star
			end
		end
	end,
}

-- Plot decorations for the Blob-dex themes, keyed by theme id. Built in studs, standing on
-- y = 0 and facing -Z, then placed in the back corner of the owner's plot.
local RAINBOW = {
	Color3.fromRGB(240, 70, 70),
	Color3.fromRGB(255, 150, 50),
	Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(90, 200, 90),
	Color3.fromRGB(70, 160, 240),
	Color3.fromRGB(150, 90, 230),
}

-- A half circle of blocks standing in the XY plane around origin: an arch you walk through.
local function arch(add: Add, origin: CFrame, radius: number, thickness: number, color: Color3)
	local segments = 10
	for index = 0, segments - 1 do
		local angle = (index + 0.5) / segments * math.pi
		add(
			Enum.PartType.Block,
			Vector3.new(radius * math.pi / segments + 0.1, thickness, 0.6),
			origin
				* CFrame.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
				* CFrame.Angles(0, 0, angle + math.pi / 2),
			color
		)
	end
end

local function upright(add: Add, height: number, width: number, y: number, color: Color3): Part
	return add(
		Enum.PartType.Cylinder,
		Vector3.new(height, width, width),
		CFrame.new(0, y, 0) * UPRIGHT,
		color
	)
end

local DECOR: { [string]: (add: Add) -> () } = {
	CloverPatch = function(add)
		local leaf = Color3.fromRGB(70, 170, 70)
		upright(add, 0.2, 5, 0.1, Color3.fromRGB(100, 190, 90))
		local spots = { Vector3.new(-1, 0, 0.6), Vector3.new(1, 0, 0.4), Vector3.new(0, 0, -1) }
		for index, spot in spots do
			local height = 1.2 + index * 0.3
			add(
				Enum.PartType.Cylinder,
				Vector3.new(height, 0.15, 0.15),
				CFrame.new(spot + Vector3.new(0, height / 2, 0)) * UPRIGHT,
				leaf
			)
			for petal = 1, 4 do
				local angle = petal / 4 * math.pi * 2
				local offset = Vector3.new(math.cos(angle) * 0.3, height, math.sin(angle) * 0.3)
				ellipsoid(
					add(
						Enum.PartType.Block,
						Vector3.new(0.6, 0.12, 0.6),
						CFrame.new(spot + offset),
						leaf
					)
				)
			end
		end
	end,
	SplashFountain = function(add)
		local stone = Color3.fromRGB(200, 205, 220)
		upright(add, 1, 5, 0.5, stone)
		local pool = upright(add, 0.1, 4.4, 1.02, Color3.fromRGB(90, 180, 255))
		pool.Material = Enum.Material.Glass
		pool.Transparency = 0.3
		upright(add, 2, 0.6, 2, stone)
		local spout = add(
			Enum.PartType.Ball,
			Vector3.one * 1.1,
			CFrame.new(0, 3.2, 0),
			Color3.fromRGB(150, 215, 255)
		)
		spout.Material = Enum.Material.Glass
		spout.Transparency = 0.35
		local splash = Instance.new("ParticleEmitter")
		splash.Color = ColorSequence.new(Color3.fromRGB(170, 225, 255))
		splash.Size = NumberSequence.new(0.3, 0)
		splash.Lifetime = NumberRange.new(0.6, 1)
		splash.Rate = 12
		splash.Speed = NumberRange.new(4, 6)
		splash.SpreadAngle = Vector2.new(25, 25)
		splash.Acceleration = Vector3.new(0, -14, 0)
		splash.Parent = spout
	end,
	CandyArch = function(add)
		for side = -1, 1, 2 do
			for index = 0, 5 do
				add(
					Enum.PartType.Cylinder,
					Vector3.new(0.5, 0.7, 0.7),
					CFrame.new(side * 2.5, 0.25 + index * 0.5, 0) * UPRIGHT,
					if index % 2 == 0
						then Color3.fromRGB(240, 70, 110)
						else Color3.fromRGB(255, 255, 255)
				)
			end
		end
		arch(add, CFrame.new(0, 3, 0), 2.5, 0.6, Color3.fromRGB(255, 150, 200))
		add(
			Enum.PartType.Ball,
			Vector3.one * 0.9,
			CFrame.new(0, 5.6, 0),
			Color3.fromRGB(255, 220, 90)
		)
	end,
	GoldTrophy = function(add)
		add(
			Enum.PartType.Block,
			Vector3.new(2.4, 1.2, 2.4),
			CFrame.new(0, 0.6, 0),
			Color3.fromRGB(110, 70, 50)
		)
		local cup = upright(add, 1.6, 1.8, 3, GOLD)
		local shiny = { upright(add, 1, 0.5, 1.7, GOLD), upright(add, 0.3, 1.2, 2.3, GOLD), cup }
		for side = -1, 1, 2 do
			table.insert(
				shiny,
				add(
					Enum.PartType.Cylinder,
					Vector3.new(0.25, 0.9, 0.9),
					CFrame.new(side * 1.05, 3.2, 0) * CFrame.Angles(0, math.rad(90), 0),
					GOLD
				)
			)
		end
		for _, part in shiny do
			part.Reflectance = 0.25
		end
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 240, 160)
		sparkles.Parent = cup
	end,
	StarLantern = function(add)
		local dark = Color3.fromRGB(50, 40, 80)
		upright(add, 4, 0.3, 2, dark)
		local glass = add(
			Enum.PartType.Block,
			Vector3.new(1.2, 1.4, 1.2),
			CFrame.new(0, 4.7, 0),
			Color3.fromRGB(200, 190, 255)
		)
		glass.Material = Enum.Material.Glass
		glass.Transparency = 0.5
		add(Enum.PartType.Block, Vector3.new(1.5, 0.2, 1.5), CFrame.new(0, 5.5, 0), dark)
		for index = 0, 2 do
			local arm = add(
				Enum.PartType.Block,
				Vector3.new(0.8, 0.18, 0.12),
				CFrame.new(0, 4.7, 0) * CFrame.Angles(0, 0, index * math.pi / 3),
				Color3.fromRGB(255, 225, 90)
			)
			arm.Material = Enum.Material.Neon
			if index == 0 then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 220, 140)
				light.Range = 12
				light.Brightness = 1.5
				light.Parent = arm
			end
		end
	end,
	-- The Great Gloop prize theme (issue #80): a small sleepy Gloop in the corner.
	GloopPuddle = function(add)
		local purple = Color3.fromRGB(143, 92, 242)
		upright(add, 0.15, 5, 0.08, Color3.fromRGB(170, 130, 250))
		ellipsoid(add(Enum.PartType.Block, Vector3.new(3, 2.6, 3), CFrame.new(0, 1.3, 0), purple))
		local dark = Color3.fromRGB(40, 20, 60)
		for side = -1, 1, 2 do
			add(
				Enum.PartType.Block,
				Vector3.new(0.6, 0.12, 0.1),
				CFrame.new(side * 0.55, 1.8, -1.45) * CFrame.Angles(0, 0, side * 0.25),
				dark
			)
		end
	end,
	RainbowGate = function(add)
		for index, color in RAINBOW do
			arch(add, CFrame.new(), 4.2 - (index - 1) * 0.35, 0.35, color)
		end
		for side = -1, 1, 2 do
			-- Fluffy cloud feet.
			ellipsoid(
				add(
					Enum.PartType.Block,
					Vector3.new(1.8, 1.2, 1.4),
					CFrame.new(side * 3.3, 0.5, 0),
					Color3.fromRGB(255, 255, 255)
				)
			)
		end
	end,
}

type Worn = {
	hat: Model?,
	hatId: string,
	size: number,
	body: BasePart?,
	propeller: BasePart?,
	top: CFrame?, -- where the hat was last put
}
local worn: { [Player]: Worn } = {}
local padColors: { [BasePart]: Color3 } = {}
local themedPads: { [Player]: BasePart } = {}
local decorations: { [Player]: Model } = {}

-- Runs a builder and returns its parts as one anchored, non-colliding Model.
local function buildModel(name: string, builder: (add: Add) -> ()): Model
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Transparency = 1
	root.Size = Vector3.one * 0.05
	model.PrimaryPart = root
	local parts: { Part } = { root }
	builder(function(shape, size, cframe, color)
		local part = Instance.new("Part")
		part.Shape = shape
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		table.insert(parts, part)
		return part
	end)
	for _, part in parts do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Parent = model
	end
	return model
end

local function buildHat(id: string): Model?
	local builder = HATS[id]
	return if builder then buildModel("BlobHat", builder) else nil
end

-- Baby pets wear the same hats (#361). Size 1 = a 1-stud-tall body; ScaleTo the wearer.
WardrobeFx.BuildHat = buildHat

-- Back corner of the plot, away from the gift box, the eggs and the POP button.
local DECOR_BACK = 15
local DECOR_SIDE = 14

local function decorCFrame(plot: Instance, pad: BasePart): CFrame?
	local anchor = plot:FindFirstChild("BlobAnchor")
	local spawnPart = plot:FindFirstChild("PlotSpawn")
	if
		not anchor
		or not anchor:IsA("BasePart")
		or not spawnPart
		or not spawnPart:IsA("BasePart")
	then
		return nil
	end
	local delta = spawnPart.Position - anchor.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local facing = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local right = facing:Cross(Vector3.yAxis)
	local spot = anchor.Position - facing * DECOR_BACK + right * DECOR_SIDE
	local ground = Vector3.new(spot.X, pad.Position.Y + pad.Size.Y / 2, spot.Z)
	return CFrame.lookAlong(ground, facing)
end

-- Shows the Blob-dex theme decoration (if the theme has one) on the owner's plot.
local function applyDecoration(owner: Player, plot: Instance, pad: BasePart, theme: string)
	local old = decorations[owner]
	if old then
		if old.Name == theme then
			return
		end
		old:Destroy()
		decorations[owner] = nil
	end
	local builder = DECOR[theme]
	local placed = if builder then decorCFrame(plot, pad) else nil
	if not builder or not placed then
		return
	end
	local model = buildModel(theme, builder)
	model:PivotTo(placed)
	model.Parent = plot
	decorations[owner] = model
end

local function themeColor(id: string): Color3?
	for _, theme in Config.Wardrobe.Themes do
		if theme.Id == id then
			return (theme :: any).Color
		end
	end
	return nil
end

local function applyTheme(owner: Player)
	local body = Hud.FindBlob(owner)
	local plot = body and body.Parent and body.Parent.Parent
	local pad = plot and plot:FindFirstChild("Pad")
	if not pad or not pad:IsA("BasePart") then
		return
	end
	local original = padColors[pad] or pad.Color
	padColors[pad] = original
	themedPads[owner] = pad
	local theme = owner:GetAttribute("Theme")
	local themeId = if typeof(theme) == "string" then theme else ""
	pad.Color = themeColor(themeId) or original
	applyDecoration(owner, plot :: Instance, pad, themeId)
end

local function update(owner: Player, clock: number)
	local state = worn[owner]
	if not state then
		return
	end
	local hatId = owner:GetAttribute("Hat")
	hatId = if typeof(hatId) == "string" then hatId else ""
	local blob = state.body and state.body.Parent
	if
		not state.body
		or not state.body:IsDescendantOf(workspace)
		or not blob
		or blob:GetAttribute("OwnerUserId") ~= owner.UserId
	then
		state.body = Hud.FindBlob(owner)
		state.propeller = nil
	end
	local body = state.body
	if hatId ~= state.hatId or (state.hat and not body) then
		if state.hat then
			state.hat:Destroy()
		end
		state.hat, state.hatId, state.size, state.propeller = nil, hatId, 1, nil
	end
	if not body or hatId == "" then
		return
	end
	if not state.hat then
		state.hat = buildHat(hatId)
		state.size = 1
		state.propeller = nil
		state.top = nil
		if state.hat then
			state.hat.Parent = workspace
		end
	end
	local hat = state.hat
	if not hat then
		return
	end
	-- Rescale only when the blob has grown or shrunk noticeably.
	local size = body.Size.Y
	if math.abs(size - state.size) / state.size > 0.02 then
		hat:ScaleTo(size)
		state.size = size
	end
	local top = body.CFrame * CFrame.new(0, size * 0.47, 0)
	if top ~= state.top then -- a blob only moves when it is fed
		state.top = top
		hat:PivotTo(top)
	end
	if not state.propeller or not state.propeller.Parent then
		local found = hat:FindFirstChild("Propeller")
		state.propeller = if found and found:IsA("BasePart") then found else nil
	end
	local propeller = state.propeller
	if propeller then
		propeller.CFrame = top * CFrame.new(0, 0.21 * size, 0) * CFrame.Angles(0, clock * 12, 0)
	end
end

local function watch(owner: Player)
	worn[owner] = { hat = nil, hatId = "", size = 1, body = nil, propeller = nil }
	owner:GetAttributeChangedSignal("Theme"):Connect(function()
		applyTheme(owner)
	end)
	task.spawn(function()
		-- The blob can appear after the attribute; retry until the pad is themed once.
		for _ = 1, 30 do
			if Hud.FindBlob(owner) then
				applyTheme(owner)
				return
			end
			task.wait(1)
		end
	end)
end

function WardrobeFx.Init()
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(owner)
		local state = worn[owner]
		worn[owner] = nil
		local pad = themedPads[owner]
		themedPads[owner] = nil
		if pad and padColors[pad] then
			pad.Color = padColors[pad]
		end
		local decoration = decorations[owner]
		decorations[owner] = nil
		if decoration then
			decoration:Destroy()
		end
		if state and state.hat then
			state.hat:Destroy()
		end
	end)
	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		for owner in worn do
			update(owner, clock)
		end
	end)
end

return table.freeze(WardrobeFx)
