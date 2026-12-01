--!strict
-- Builds the cosmetic treat Tools (issue #230) from simple welded parts. Original art, no assets.
-- Every Tool stands +Y up with its front at -Z. The Handle is a small invisible upright cube at
-- the origin; every visible part is welded to it at its offset, so Grip alone decides how it is held.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local settings = Config.Season.Treats

type Item = typeof(settings.Items[1])
-- Adds one visible part at a CFrame relative to the Handle. A Cylinder's size is given as
-- (diameter, height, diameter) and stands on Y.
type Add = (Enum.PartType, Vector3, CFrame, Color3, Enum.Material?) -> ()

local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X; this stands it on Y
local LAY_ALONG_X = UPRIGHT:Inverse() -- cancels UPRIGHT for a cylinder that should lie along X
local WHITE = Color3.fromRGB(250, 252, 255)
local RED = Color3.fromRGB(235, 60, 75)
local GINGER = Color3.fromRGB(190, 115, 60)
local COCOA = Color3.fromRGB(110, 65, 40)

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- A Tool with its invisible Handle, plus the `add` helper that welds parts to that Handle.
local function newTool(item: Item, grip: CFrame): (Tool, Part, Add)
	local tool = Instance.new("Tool")
	tool.Name = item.Name
	tool.CanBeDropped = false
	tool.Grip = grip
	tool:AddTag(settings.Tag)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * settings.HandleSize
	handle.Transparency = 1
	handle.Massless = true
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Parent = tool

	local function add(shape, size, cf, color, material)
		local part = Instance.new("Part")
		if shape == Cylinder then
			part.Size = Vector3.new(size.Y, size.X, size.Z)
			cf = cf * UPRIGHT
		else
			part.Size = size
		end
		if shape == Ball and (size.X ~= size.Y or size.Y ~= size.Z) then
			-- A Ball part must stay round, so an oval is a block wearing a sphere mesh.
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		else
			part.Shape = shape
		end
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Massless = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CFrame = cf
		local weld = Instance.new("Weld") -- explicit offset, so it holds before parenting
		weld.Part0, weld.Part1, weld.C0 = handle, part, cf
		weld.Parent = part
		part.Parent = tool
	end
	return tool, handle, add
end

local function cocoa(item: Item): (Tool, Part)
	local tool, handle, add = newTool(item, at(0, -0.3, 0))
	add(Cylinder, Vector3.new(1.1, 1.3, 1.1), at(0, 0, 0), RED) -- mug
	add(Cylinder, Vector3.new(0.9, 0.1, 0.9), at(0, 0.6, 0), COCOA)
	add(Ball, Vector3.new(0.9, 0.5, 0.9), at(0, 0.85, 0), WHITE) -- whipped cream
	add(Ball, Vector3.one * 0.3, at(0.2, 1.05, 0.1), Color3.fromRGB(255, 220, 230)) -- marshmallows
	add(Ball, Vector3.one * 0.3, at(-0.15, 1.05, -0.2), WHITE)
	add(Block, Vector3.new(0.2, 0.8, 0.25), at(0.75, 0, 0), RED) -- mug handle
	add(Block, Vector3.new(0.35, 0.15, 0.25), at(0.62, 0.35, 0), RED)
	add(Block, Vector3.new(0.35, 0.15, 0.25), at(0.62, -0.35, 0), RED)
	return tool, handle
end

local function cookie(item: Item): (Tool, Part)
	local tool, handle, add = newTool(item, CFrame.identity)
	add(Cylinder, Vector3.new(2.3, 0.12, 2.3), at(0, 0, 0), WHITE) -- plate
	add(Cylinder, Vector3.new(1.8, 0.3, 1.8), at(0, 0.21, 0), Color3.fromRGB(215, 160, 95))
	for _, chip in { { 0.4, 0.3 }, { -0.5, 0.2 }, { 0.1, -0.5 }, { -0.2, -0.1 }, { 0.6, -0.3 } } do
		add(Ball, Vector3.one * 0.25, at(chip[1], 0.38, chip[2]), COCOA)
	end
	return tool, handle
end

local function gingerbread(item: Item): (Tool, Part)
	local tool, handle, add = newTool(item, CFrame.identity)
	add(Block, Vector3.new(0.9, 1.1, 0.3), at(0, 0, 0), GINGER) -- body
	add(Ball, Vector3.new(0.8, 0.8, 0.3), at(0, 0.85, 0), GINGER) -- head
	add(Block, Vector3.new(1.8, 0.35, 0.3), at(0, 0.3, 0), GINGER) -- arms
	add(Block, Vector3.new(0.4, 0.8, 0.3), at(-0.22, -0.9, 0), GINGER) -- legs
	add(Block, Vector3.new(0.4, 0.8, 0.3), at(0.22, -0.9, 0), GINGER)
	add(Ball, Vector3.one * 0.12, at(-0.15, 0.92, -0.17), WHITE) -- icing eyes
	add(Ball, Vector3.one * 0.12, at(0.15, 0.92, -0.17), WHITE)
	add(Ball, Vector3.one * 0.18, at(0, 0.3, -0.17), RED) -- buttons
	add(Ball, Vector3.one * 0.18, at(0, -0.1, -0.17), RED)
	return tool, handle
end

local function candyCane(item: Item): (Tool, Part)
	local tool, handle, add = newTool(item, at(0, -0.8, 0))
	for i = 0, 4 do -- red and white stripes up the shaft
		local color = if i % 2 == 0 then RED else WHITE
		add(Cylinder, Vector3.new(0.32, 0.45, 0.32), at(0, -0.9 + i * 0.45, 0), color)
	end
	add(Cylinder, Vector3.new(0.32, 0.6, 0.32), at(0.28, 1.28, 0) * LAY_ALONG_X, WHITE) -- the hook
	add(Cylinder, Vector3.new(0.32, 0.5, 0.32), at(0.56, 1.05, 0), RED)
	return tool, handle
end

local BUILDERS: { [string]: (Item) -> (Tool, Part) } = {
	Cocoa = cocoa,
	Cookie = cookie,
	Gingerbread = gingerbread,
	CandyCane = candyCane,
}

local function emitter(name: string, color: Color3, rise: number, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Color = ColorSequence.new(color)
	e.Lifetime = settings.ParticleLifetime
	e.Speed = settings.ParticleSpeed
	e.SpreadAngle = Vector2.new(35, 35)
	e.Acceleration = Vector3.new(0, rise, 0)
	e.Size = NumberSequence.new(settings.ParticleSize)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rate = 0
	e.Enabled = false
	e.Parent = parent
	return e
end

local TreatTools = {}

-- One Tool for a Config.Season.Treats.Items entry; clone it per player.
function TreatTools.build(item: Item): Tool
	local tool, handle = BUILDERS[item.Id](item)
	local attachment = Instance.new("Attachment")
	attachment.Name = "Fx"
	attachment.Position = Vector3.new(0, item.FxY, 0)
	attachment.Parent = handle
	emitter("Burst", item.FxColor, item.FxRise, attachment)
	if item.Id == "Cocoa" then
		local steam = emitter("Steam", item.FxColor, item.FxRise, attachment)
		steam.Rate = settings.IdleSteamRate
		steam.Enabled = true
	end
	return tool
end

return TreatTools
