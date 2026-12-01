--!strict
-- Builds the cosmetic treat Tools (issue #230) from simple welded parts. Original art, no assets.
-- Every Tool stands +Y up with its front at -Z, so the default grip holds it upright.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local settings = Config.Season.Treats

local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X; this stands it on Y
local WHITE = Color3.fromRGB(250, 252, 255)
local RED = Color3.fromRGB(235, 60, 75)
local GINGER = Color3.fromRGB(190, 115, 60)
local COCOA = Color3.fromRGB(110, 65, 40)

type Spec = {
	shape: Enum.PartType,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
}
type Recipe = { grip: CFrame, parts: { Spec } } -- the first part is the Handle

local function block(size: Vector3, at: CFrame, color: Color3): Spec
	return { shape = Block, size = size, at = at, color = color }
end

local function ball(size: Vector3, at: CFrame, color: Color3): Spec
	return { shape = Ball, size = size, at = at, color = color }
end

local function disc(diameter: number, height: number, at: CFrame, color: Color3): Spec
	return {
		shape = Cylinder,
		size = Vector3.new(height, diameter, diameter),
		at = at * UPRIGHT,
		color = color,
	}
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function cocoa(): Recipe
	local parts = {
		disc(1.1, 1.3, at(0, 0, 0), RED), -- mug (Handle)
		disc(0.9, 0.1, at(0, 0.6, 0), COCOA),
		ball(Vector3.new(0.9, 0.5, 0.9), at(0, 0.85, 0), WHITE), -- whipped cream
		ball(Vector3.one * 0.3, at(0.2, 1.05, 0.1), Color3.fromRGB(255, 220, 230)), -- marshmallows
		ball(Vector3.one * 0.3, at(-0.15, 1.05, -0.2), WHITE),
		block(Vector3.new(0.2, 0.8, 0.25), at(0.75, 0, 0), RED), -- mug handle
		block(Vector3.new(0.35, 0.15, 0.25), at(0.62, 0.35, 0), RED),
		block(Vector3.new(0.35, 0.15, 0.25), at(0.62, -0.35, 0), RED),
	}
	return { grip = at(0, -0.3, 0), parts = parts }
end

local function cookie(): Recipe
	local parts = {
		disc(2.3, 0.12, at(0, 0, 0), WHITE), -- plate (Handle)
		disc(1.8, 0.3, at(0, 0.21, 0), Color3.fromRGB(215, 160, 95)),
	}
	for _, chip in { { 0.4, 0.3 }, { -0.5, 0.2 }, { 0.1, -0.5 }, { -0.2, -0.1 }, { 0.6, -0.3 } } do
		table.insert(parts, ball(Vector3.one * 0.25, at(chip[1], 0.38, chip[2]), COCOA))
	end
	return { grip = at(0, 0, 0), parts = parts }
end

local function gingerbread(): Recipe
	local parts = {
		block(Vector3.new(0.9, 1.1, 0.3), at(0, 0, 0), GINGER), -- body (Handle)
		ball(Vector3.new(0.8, 0.8, 0.3), at(0, 0.85, 0), GINGER),
		block(Vector3.new(1.8, 0.35, 0.3), at(0, 0.3, 0), GINGER), -- arms
		block(Vector3.new(0.4, 0.8, 0.3), at(-0.22, -0.9, 0), GINGER), -- legs
		block(Vector3.new(0.4, 0.8, 0.3), at(0.22, -0.9, 0), GINGER),
		ball(Vector3.one * 0.12, at(-0.15, 0.92, -0.17), WHITE), -- icing eyes
		ball(Vector3.one * 0.12, at(0.15, 0.92, -0.17), WHITE),
		ball(Vector3.one * 0.18, at(0, 0.3, -0.17), RED), -- buttons
		ball(Vector3.one * 0.18, at(0, -0.1, -0.17), RED),
	}
	return { grip = at(0, 0, 0), parts = parts }
end

local function candyCane(): Recipe
	local parts = {}
	for i = 0, 4 do -- red and white stripes up the shaft
		local color = if i % 2 == 0 then RED else WHITE
		table.insert(parts, disc(0.32, 0.45, at(0, -0.9 + i * 0.45, 0), color))
	end
	table.insert(parts, {
		shape = Cylinder,
		size = Vector3.new(0.6, 0.32, 0.32), -- the hook, lying along X
		at = at(0.28, 1.28, 0),
		color = WHITE,
	})
	table.insert(parts, disc(0.32, 0.5, at(0.56, 1.05, 0), RED))
	return { grip = at(0, -0.8, 0), parts = parts }
end

local RECIPES: { [string]: () -> Recipe } = {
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
function TreatTools.build(item: typeof(settings.Items[1])): Tool
	local recipe = RECIPES[item.Id]()
	local tool = Instance.new("Tool")
	tool.Name = item.Name
	tool.CanBeDropped = false
	tool.Grip = recipe.grip
	tool:AddTag(settings.Tag)

	local handle: Part? = nil
	for _, spec in recipe.parts do
		local part = Instance.new("Part")
		part.Size = spec.size
		if spec.shape == Ball and (spec.size.X ~= spec.size.Y or spec.size.Y ~= spec.size.Z) then
			-- A Ball part must stay round, so an oval is a block wearing a sphere mesh.
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		else
			part.Shape = spec.shape
		end
		part.Color = spec.color
		part.Material = spec.material or Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		if handle then
			part.Massless = true
			part.CFrame = handle.CFrame * spec.at
			local weld = Instance.new("Weld") -- explicit offset, so it holds before parenting
			weld.Part0, weld.Part1, weld.C0 = handle, part, spec.at
			weld.Parent = part
		else
			part.Name = "Handle"
			handle = part
		end
		part.Parent = tool
	end

	local fx = item.Fx
	local attachment = Instance.new("Attachment")
	attachment.Name = "Fx"
	attachment.Position = Vector3.new(0, fx.Y, 0)
	attachment.Parent = handle
	emitter("Burst", fx.Color, fx.Rise, attachment)
	if item.Id == "Cocoa" then
		local steam = emitter("Steam", fx.Color, fx.Rise, attachment)
		steam.Rate = settings.IdleSteamRate
		steam.Enabled = true
	end
	return tool
end

return TreatTools
