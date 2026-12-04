--!strict

local BabyClothes = require(script.Parent.BabyClothes)

local ball = Enum.PartType.Ball
local block = Enum.PartType.Block
local cylinder = Enum.PartType.Cylinder
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local white = rgb(255, 250, 242)
local gold = rgb(255, 211, 95)
local pink = rgb(255, 130, 174)
local mint = rgb(111, 213, 142)
local blue = rgb(117, 205, 255)
local brown = rgb(145, 93, 56)
local ink = rgb(61, 57, 78)

type Detail = { Shape: Enum.PartType, Size: Vector3, Offset: Vector3, Color: Color3, Turn: CFrame? }
local function piece(
	shape: Enum.PartType,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	turn: CFrame?
): Detail
	return { Shape = shape, Size = size, Offset = offset, Color = color, Turn = turn }
end

local function bead(color: Color3, x: number, y: number, z: number, width: number): Detail
	return piece(ball, Vector3.one * width, Vector3.new(x, y, z), color)
end

local function cap(color: Color3, width: number, height: number, y: number): Detail
	return piece(ball, Vector3.new(width, height, width), Vector3.new(0, y, 0), color)
end

local function band(color: Color3, width: number, height: number, y: number): Detail
	return piece(
		cylinder,
		Vector3.new(height, width, width),
		Vector3.new(0, y, 0),
		color,
		CFrame.Angles(0, 0, math.pi / 2)
	)
end

local function flecks(color: Color3, width: number): { Detail }
	return {
		bead(color, -0.64, 0.52, -0.52, width),
		bead(color, 0.52, 0.76, -0.37, width),
		bead(color, 0.19, 0.94, -0.32, width),
		bead(color, -0.76, -0.24, -0.53, width),
	}
end

local function crown(colors: { Color3 }, y: number, width: number): { Detail }
	local details = {}
	for i, color in colors do
		local angle = i / #colors * 2 * math.pi
		table.insert(details, bead(color, math.cos(angle) * 0.48, y, math.sin(angle) * 0.48, width))
	end
	return details
end

local function cloud(color: Color3): { Detail }
	return { cap(color, 0.49, 0.19, 1.21), bead(color, 0.08, 1.37, 0, 0.24) }
end

local function wings(color: Color3): { Detail }
	return {
		piece(
			block,
			Vector3.new(0.22, 0.43, 0.04),
			Vector3.new(-0.68, 0.45, 0.66),
			color,
			CFrame.Angles(0, 0, math.pi / 4)
		),
		piece(
			block,
			Vector3.new(0.22, 0.43, 0.04),
			Vector3.new(0.68, 0.45, 0.66),
			color,
			CFrame.Angles(0, 0, -math.pi / 4)
		),
	}
end

local details: { [string]: { Detail } } = {
	Dewdrop = { bead(white, -0.36, 0.74, -0.52, 0.17) },
	Sprout = {
		piece(
			ball,
			Vector3.new(0.33, 0.1, 0.16),
			Vector3.new(-0.23, 1, 0),
			mint,
			CFrame.Angles(0, 0, -0.5)
		),
		piece(
			ball,
			Vector3.new(0.33, 0.1, 0.16),
			Vector3.new(0.23, 1, 0),
			mint,
			CFrame.Angles(0, 0, 0.5)
		),
	},
	Pebbleberry = flecks(rgb(86, 107, 136), 0.13),
	Toastie = { cap(brown, 0.65, 0.16, 0.86) },
	Mossbun = crown({ mint, mint, mint, mint, mint, mint }, 0.9, 0.23),
	Drizzle = cloud(rgb(175, 194, 220)),
	Crumb = flecks(brown, 0.16),
	["Pudding Pip"] = { cap(brown, 0.63, 0.16, 0.88) },
	Bloop = { bead(mint, 0.72, 0.55, -0.46, 0.24) },
	Snackle = {
		piece(
			block,
			Vector3.new(0.2, 0.12, 0.06),
			Vector3.new(0.26, -0.17, -0.96),
			gold,
			CFrame.Angles(0, 0, 0.3)
		),
	},
	Marshmallo = { cap(white, 0.83, 0.25, 0.56) },
	Teacup = { band(rgb(165, 227, 227), 0.97, 0.24, -0.64), bead(white, 0.83, -0.57, 0, 0.19) },
	Lintball = crown({ white, white, white, white, white }, 0.85, 0.18),
	Gumball = flecks(gold, 0.15),
	Fizzlet = { bead(gold, -0.33, 1.1, 0, 0.18), bead(white, 0.25, 1.36, 0, 0.12) },
	Waffleby = { band(brown, 0.53, 0.06, 0.89), band(gold, 0.46, 0.07, 0.97) },
	Sorbetto = { cap(rgb(179, 206, 255), 0.63, 0.34, 0.87) },
	Picklet = flecks(rgb(94, 125, 52), 0.21),
	Kettlebop = cloud(white),
	Bramble = crown({ ink, ink, ink, ink, ink }, 0.92, 0.18),
	Lilypad = { band(rgb(63, 145, 103), 1.17, 0.05, -0.97), bead(pink, 0.86, -0.83, 0, 0.19) },
	["Cocoa Drop"] = {
		piece(
			block,
			Vector3.new(0.34, 0.24, 0.33),
			Vector3.new(0, 1, 0),
			white,
			CFrame.Angles(0, 0.4, 0.2)
		),
	},
	Zigzag = wings(ink),
	Sneezle = { bead(pink, 0, 0.02, -1, 0.14) },
	Cloudlet = cloud(white),
	Mochi = flecks(pink, 0.1),
	Glimmer = { bead(white, 0.43, 0.7, -0.55, 0.15) },
	Prismo = crown({ pink, gold, blue }, 1, 0.16),
	["Lava Lump"] = flecks(gold, 0.23),
	Snowglobe = { band(blue, 0.94, 0.14, -0.85), bead(white, 0, 1, 0, 0.25) },
	Zapple = {
		piece(
			block,
			Vector3.new(0.11, 0.31, 0.09),
			Vector3.new(0, 1.07, 0),
			gold,
			CFrame.Angles(0, 0, 0.7)
		),
	},
	Moonmelon = { cap(gold, 0.71, 0.15, 0.78) },
	Sugarcube = flecks(blue, 0.1),
	Tidepool = crown({ pink, pink, pink, pink, pink }, 0.85, 0.12),
	Pinwheel = crown({ pink, blue, white, gold }, 1, 0.17),
	Bubblebuns = { bead(blue, -0.47, 0.86, 0, 0.27), bead(blue, 0.47, 0.86, 0, 0.27) },
	Auroraloo = crown({ mint, pink, blue }, 1.21, 0.22),
	Tickety = { band(gold, 0.54, 0.13, 0.96), bead(ink, 0, 1.1, -0.06, 0.12) },
	Geodie = crown({ ink, pink, ink, blue, ink, mint }, 0.9, 0.25),
	Kitewing = wings(white),
	Lanternlee = { band(brown, 0.54, 0.06, 0.88), band(gold, 0.35, 0.13, 0.99) },
	Rumbles = cloud(ink),
	["Nova Bean"] = { bead(gold, 0, 1, 0, 0.34) },
	["Sunbeam Blob"] = crown({ gold, gold, gold, gold, gold, gold, gold, gold }, 0.94, 0.18),
	Rainbowl = {
		band(blue, 1.04, 0.2, -0.7),
		band(pink, 1.06, 0.08, -0.54),
		band(gold, 1.07, 0.07, -0.43),
	},
	Orbiton = { band(rgb(206, 188, 255), 1.35, 0.06, -0.26), bead(white, 1.22, 0.76, 0.2, 0.18) },
	Moonjelly = crown({ white, blue, white, blue, white, blue }, -0.94, 0.19),
	["Sundae Supreme"] = {
		band(brown, 0.78, 0.17, -0.8),
		cap(white, 0.62, 0.26, 0.88),
		bead(rgb(200, 38, 76), 0, 1.24, 0, 0.21),
	},
	["Gloopstar Jr"] = crown({ pink, gold, mint, blue }, 1.22, 0.23),
	["Bitty Bang"] = crown({ pink, white, pink, white }, 1.04, 0.15),
	Everbloom = crown({ pink, gold, mint, pink, gold, mint }, 0.94, 0.23),
	Greatling = {
		bead(blue, -0.92, 0.3, 0, 0.31),
		bead(blue, 0.92, 0.3, 0, 0.31),
		cap(ink, 0.72, 0.09, 0.96),
	},
}

local FACE_INK = Color3.fromRGB(30, 39, 56)
local FACE_SHINE = Color3.new(1, 1, 1)
local FACE_CHEEK = Color3.fromRGB(255, 118, 158)
local FACE_SMILE_PIXELS = 14 -- stroke width on the 800 px wide face canvas
-- A round Frame on the face canvas: centre (x, y) and size (w, h) as fractions of the face.
local function dot(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(w, h)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

-- Built once. The face sits on the baby's front (the way it walks), so it turns with the baby,
-- and everything is sized in fractions of the part, so it grows with the rarity size.
local function addFace(baby: Part): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = baby
	for _, side in { -1, 1 } do
		dot(gui, 0.5 + side * 0.14, 0.4, 0.14, 0.17, FACE_INK)
		dot(gui, 0.5 + side * 0.14 + 0.02, 0.35, 0.05, 0.06, FACE_SHINE)
		local cheek = dot(gui, 0.5 + side * 0.25, 0.6, 0.12, 0.1, FACE_CHEEK)
		cheek.BackgroundTransparency = 0.25
	end
	-- Smile: the lower half of an outlined oval, clipped by a box half its height.
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.fromScale(0.5, 0.56)
	box.Size = UDim2.fromScale(0.18, 0.08)
	box.BackgroundTransparency = 1
	box.ClipsDescendants = true
	box.Parent = gui
	local arc = dot(box, 0.5, 0, 1, 2, FACE_INK)
	arc.BackgroundTransparency = 1
	local line = Instance.new("UIStroke")
	line.Color = FACE_INK
	line.Thickness = FACE_SMILE_PIXELS
	line.Parent = arc
	return gui
end

local BabyLooks = { AddFace = addFace }

function BabyLooks.Apply(body: Part, id: string)
	for _, detail in details[id] or {} do
		BabyClothes.Piece(body, detail.Shape, detail.Size, detail.Offset, detail.Color, detail.Turn)
	end
end

return table.freeze(BabyLooks)
