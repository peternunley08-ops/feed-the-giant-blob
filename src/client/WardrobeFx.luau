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
}

type Worn = { hat: Model?, hatId: string, size: number }
local worn: { [Player]: Worn } = {}
local padColors: { [BasePart]: Color3 } = {}
local themedPads: { [Player]: BasePart } = {}

local function buildHat(id: string): Model?
	local builder = HATS[id]
	if not builder then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "BlobHat"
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
	pad.Color = (if typeof(theme) == "string" then themeColor(theme) else nil) or original
end

local function update(owner: Player, clock: number)
	local state = worn[owner]
	if not state then
		return
	end
	local hatId = owner:GetAttribute("Hat")
	hatId = if typeof(hatId) == "string" then hatId else ""
	local body = Hud.FindBlob(owner)
	if hatId ~= state.hatId or (state.hat and not body) then
		if state.hat then
			state.hat:Destroy()
		end
		state.hat, state.hatId, state.size = nil, hatId, 1
	end
	if not body or hatId == "" then
		return
	end
	if not state.hat then
		state.hat = buildHat(hatId)
		state.size = 1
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
	local top = body.CFrame * CFrame.new(0, body.Size.Y * 0.47, 0)
	hat:PivotTo(top)
	local propeller = hat:FindFirstChild("Propeller")
	if propeller and propeller:IsA("BasePart") then
		propeller.CFrame = top * CFrame.new(0, 0.21 * size, 0) * CFrame.Angles(0, clock * 12, 0)
	end
end

local function watch(owner: Player)
	worn[owner] = { hat = nil, hatId = "", size = 1 }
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
