--!strict
-- Shared part helpers for Blobmas client decor (ChristmasDecor, ChristmasVillage).

local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder

local WHITE = Color3.fromRGB(250, 252, 255)
local SNOW = Color3.fromRGB(236, 244, 255)
local PINE = Color3.fromRGB(40, 140, 85)
local PINE_DARK = Color3.fromRGB(28, 110, 70)
local TRUNK = Color3.fromRGB(125, 80, 50)
local RED = Color3.fromRGB(235, 60, 75)
local GOLD = Color3.fromRGB(255, 205, 70)
local GINGER = Color3.fromRGB(190, 115, 60)
local ORANGE = Color3.fromRGB(255, 140, 50)
local COAL = Color3.fromRGB(35, 30, 40)
local BULBS = {
	RED,
	GOLD,
	Color3.fromRGB(80, 210, 120),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(255, 130, 200),
}

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function pick(rng: Random, list: { Color3 }): Color3
	return list[rng:NextInteger(1, #list)]
end

export type Builder = {
	part: (
		shape: Enum.PartType,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material?
	) -> Part,
	disc: (
		base: CFrame,
		y: number,
		height: number,
		width: number,
		color: Color3,
		material: Enum.Material?
	) -> Part,
	bulb: (cframe: CFrame, color: Color3, size: number) -> Part,
}

local function makeBuilder(parent: Instance): Builder
	local function part(
		shape: Enum.PartType,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material?
	): Part
		local p = Instance.new("Part")
		if shape == Ball and (size.X ~= size.Y or size.Y ~= size.Z) then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		else
			p.Shape = shape
		end
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	local function bulb(cframe: CFrame, color: Color3, size: number): Part
		return part(Ball, Vector3.one * size, cframe, color, Enum.Material.Neon)
	end

	local function disc(
		base: CFrame,
		y: number,
		height: number,
		width: number,
		color: Color3,
		material: Enum.Material?
	): Part
		return part(
			Cylinder,
			Vector3.new(height, width, width),
			base * CFrame.new(0, y + height / 2, 0) * UPRIGHT,
			color,
			material
		)
	end

	return {
		part = part,
		disc = disc,
		bulb = bulb,
	}
end

return {
	makeBuilder = makeBuilder,
	pick = pick,
	WHITE = WHITE,
	SNOW = SNOW,
	PINE = PINE,
	PINE_DARK = PINE_DARK,
	TRUNK = TRUNK,
	RED = RED,
	GOLD = GOLD,
	GINGER = GINGER,
	ORANGE = ORANGE,
	COAL = COAL,
	BULBS = BULBS,
	UPRIGHT = UPRIGHT,
	Ball = Ball,
	Block = Block,
	Cylinder = Cylinder,
}
