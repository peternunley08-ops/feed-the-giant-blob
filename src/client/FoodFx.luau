--!strict

local Startup = require(script.Parent.Startup)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

local FoodFx = {}
local reacting: { [Model]: boolean } = {}
-- Candy-bright procedural snacks, about 1 stud across at scale 1. Each is built once,
-- then cloned per throw. Every part is a visual only: no collision, touch, query or shadow.
type Build = (
	add: (shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3) -> Part
) -> ()

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X; this stands it up

local function wedgeSlice(
	add,
	thickness: number,
	width: number,
	length: number,
	y: number,
	color: Color3
)
	-- Two right-angle wedges laid flat make one slice: tip at -Z, wide crust end at +Z.
	local half = width / 2
	add(
		Enum.PartType.Wedge,
		Vector3.new(thickness, half, length),
		CFrame.new(-half / 2, y, 0) * UPRIGHT,
		color
	)
	add(
		Enum.PartType.Wedge,
		Vector3.new(thickness, half, length),
		CFrame.new(half / 2, y, 0) * CFrame.Angles(0, 0, math.rad(-90)),
		color
	)
end

local builders: { [string]: { trail: Color3, build: Build } } = {
	Apple = {
		trail = Color3.fromRGB(255, 90, 90),
		build = function(add)
			add(Enum.PartType.Ball, Vector3.one, CFrame.new(), Color3.fromRGB(235, 45, 50))
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.3, 0.08, 0.08),
				CFrame.new(0, 0.55, 0) * UPRIGHT,
				Color3.fromRGB(110, 70, 40)
			)
			add(
				Enum.PartType.Block,
				Vector3.new(0.36, 0.05, 0.2),
				CFrame.new(0.17, 0.6, 0) * CFrame.Angles(0, 0, math.rad(25)),
				Color3.fromRGB(80, 200, 70)
			)
		end,
	},
	Burger = {
		trail = Color3.fromRGB(255, 190, 90),
		build = function(add)
			local bun = Color3.fromRGB(240, 165, 75)
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.22, 1, 1),
				CFrame.new(0, -0.32, 0) * UPRIGHT,
				bun
			)
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.2, 1.06, 1.06),
				CFrame.new(0, -0.12, 0) * UPRIGHT,
				Color3.fromRGB(120, 65, 35)
			)
			add(
				Enum.PartType.Block,
				Vector3.new(0.92, 0.05, 0.92),
				CFrame.new(0, 0.0, 0) * CFrame.Angles(0, math.rad(45), 0),
				Color3.fromRGB(255, 205, 40)
			)
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.07, 1.12, 1.12),
				CFrame.new(0, 0.06, 0) * UPRIGHT,
				Color3.fromRGB(110, 215, 80)
			)
			local top =
				add(Enum.PartType.Block, Vector3.new(1, 0.55, 1), CFrame.new(0, 0.24, 0), bun)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = top
			for _, spot in
				{
					Vector3.new(0.2, 0.48, 0.1),
					Vector3.new(-0.18, 0.47, -0.12),
					Vector3.new(0.02, 0.5, -0.25),
					Vector3.new(-0.05, 0.49, 0.25),
				}
			do
				add(
					Enum.PartType.Ball,
					Vector3.one * 0.09,
					CFrame.new(spot),
					Color3.fromRGB(255, 245, 220)
				)
			end
		end,
	},
	Pizza = {
		trail = Color3.fromRGB(255, 210, 80),
		build = function(add)
			wedgeSlice(add, 0.12, 0.9, 1, 0, Color3.fromRGB(235, 175, 80))
			wedgeSlice(add, 0.05, 0.8, 0.92, 0.08, Color3.fromRGB(255, 215, 70))
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.92, 0.2, 0.2),
				CFrame.new(0, 0.03, 0.5),
				Color3.fromRGB(215, 140, 55)
			)
			for _, spot in
				{
					Vector3.new(0, 0.12, 0.25),
					Vector3.new(-0.17, 0.12, 0.33),
					Vector3.new(0.17, 0.12, 0.33),
					Vector3.new(0, 0.12, -0.05),
				}
			do
				add(
					Enum.PartType.Cylinder,
					Vector3.new(0.03, 0.17, 0.17),
					CFrame.new(spot) * UPRIGHT,
					Color3.fromRGB(215, 45, 45)
				)
			end
		end,
	},
	Cake = {
		trail = Color3.fromRGB(255, 150, 200),
		build = function(add)
			wedgeSlice(add, 0.5, 0.8, 1, -0.1, Color3.fromRGB(255, 225, 170))
			wedgeSlice(add, 0.12, 0.84, 1.04, 0.21, Color3.fromRGB(255, 130, 185))
			add(
				Enum.PartType.Ball,
				Vector3.one * 0.24,
				CFrame.new(0, 0.38, 0.3),
				Color3.fromRGB(225, 20, 50)
			)
			local sprinkles = {
				Color3.fromRGB(80, 200, 255),
				Color3.fromRGB(255, 240, 80),
				Color3.fromRGB(120, 230, 120),
			}
			for index, spot in
				{
					Vector3.new(-0.15, 0.28, 0.2),
					Vector3.new(0.12, 0.28, 0.05),
					Vector3.new(0.05, 0.28, 0.4),
				}
			do
				add(
					Enum.PartType.Block,
					Vector3.new(0.12, 0.03, 0.04),
					CFrame.new(spot) * CFrame.Angles(0, index, 0),
					sprinkles[index]
				)
			end
		end,
	},
	["Rainbow Donut"] = {
		trail = Color3.fromRGB(190, 130, 255),
		build = function(add)
			-- A ring of balls reads as a torus; the frosting balls run through the rainbow.
			local count = 10
			for index = 1, count do
				local angle = (index / count) * math.pi * 2
				local offset = Vector3.new(math.cos(angle) * 0.36, 0, math.sin(angle) * 0.36)
				add(
					Enum.PartType.Ball,
					Vector3.one * 0.38,
					CFrame.new(offset - Vector3.yAxis * 0.04),
					Color3.fromRGB(225, 170, 95)
				)
				add(
					Enum.PartType.Ball,
					Vector3.one * 0.33,
					CFrame.new(offset + Vector3.yAxis * 0.07),
					Color3.fromHSV(index / count, 0.6, 1)
				)
			end
		end,
	},
	["Galaxy Sundae"] = {
		trail = Color3.fromRGB(110, 120, 255),
		build = function(add)
			add(
				Enum.PartType.Cylinder,
				Vector3.new(0.45, 0.6, 0.6),
				CFrame.new(0, -0.3, 0) * UPRIGHT,
				Color3.fromRGB(215, 150, 70)
			)
			local function scoop(size: Vector3, y: number, color: Color3)
				local part = add(Enum.PartType.Block, size, CFrame.new(0, y, 0), color)
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = part
			end
			scoop(Vector3.new(0.78, 0.5, 0.78), 0.05, Color3.fromRGB(120, 60, 200))
			scoop(Vector3.new(0.55, 0.4, 0.55), 0.3, Color3.fromRGB(80, 110, 235))
			scoop(Vector3.new(0.3, 0.28, 0.3), 0.5, Color3.fromRGB(190, 120, 255))
			for _, spot in
				{
					Vector3.new(0.25, 0.15, 0.2),
					Vector3.new(-0.22, 0.2, -0.15),
					Vector3.new(0.05, 0.36, -0.25),
				}
			do
				add(Enum.PartType.Ball, Vector3.one * 0.06, CFrame.new(spot), Color3.new(1, 1, 1))
			end
			-- Four-point star sparkle on top.
			local gold = Color3.fromRGB(255, 225, 60)
			local star =
				add(Enum.PartType.Block, Vector3.new(0.3, 0.06, 0.06), CFrame.new(0, 0.72, 0), gold)
			star.Material = Enum.Material.Neon
			local star2 =
				add(Enum.PartType.Block, Vector3.new(0.06, 0.3, 0.06), CFrame.new(0, 0.72, 0), gold)
			star2.Material = Enum.Material.Neon
		end,
	},
}

local templates: { [string]: Model } = {}

local function makeVisual(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
end

local function foodTemplate(foodId: string): Model?
	local existing = templates[foodId]
	if existing then
		return existing
	end
	local spec = builders[foodId]
	if not spec then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Food"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Transparency = 1
	root.Size = Vector3.one * 0.2
	makeVisual(root)
	root.Parent = model
	model.PrimaryPart = root
	spec.build(function(shape, size, cframe, color)
		local part = Instance.new("Part")
		makeVisual(part)
		part.Shape = shape
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0.06
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.25, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.25, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(spec.trail)
	trail.Lifetime = 0.22
	trail.LightEmission = 0.6
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.FaceCamera = true
	trail.Parent = root
	templates[foodId] = model
	return model
end

function FoodFx.FindBlob(ownerId: number): (Model?, BasePart?)
	local map = workspace:FindFirstChild("Map")
	for _, plot in CollectionService:GetTagged("Plot") do
		if map and plot:IsA("Model") and plot:IsDescendantOf(map) then
			local blob = plot:FindFirstChild("Blob")
			if blob and blob:IsA("Model") and blob:GetAttribute("OwnerUserId") == ownerId then
				local mouth = blob:FindFirstChild("Mouth")
				if mouth and mouth:IsA("BasePart") then
					return blob, mouth
				end
			end
		end
	end
	return nil, nil
end

local function chomp(blob: Model)
	if reacting[blob] then
		return
	end
	reacting[blob] = true
	local copies: { [Part]: { part: Part, transparency: number } } = {}
	for _, source in blob:GetChildren() do
		if source:IsA("Part") then
			local copy = Instance.new("Part")
			makeVisual(copy)
			copy.Shape = source.Shape
			copy.Material = source.Material
			copy.TopSurface = Enum.SurfaceType.Smooth
			copy.BottomSurface = Enum.SurfaceType.Smooth
			copies[source] = { part = copy, transparency = source.LocalTransparencyModifier }
			source.LocalTransparencyModifier = 1
		end
	end

	local highlight = blob:FindFirstChild("TierHighlight")
	local highlightEnabled: boolean? = nil
	if next(copies) and highlight and highlight:IsA("Highlight") then
		highlightEnabled = highlight.Enabled
		highlight.Enabled = false
	end

	local elapsed = 0
	while elapsed < 0.23 and blob:IsDescendantOf(workspace) do
		local progress = elapsed / 0.23
		local pivot = blob:GetPivot()
		local wobble = pivot
			* CFrame.Angles(0, 0, math.sin(progress * 4 * math.pi) * (1 - progress) * 0.14)
		local bite = math.sin(math.min(progress * 2, 1) * math.pi)
		local sourceRemoved = false
		for source, visual in copies do
			if not source.Parent then
				sourceRemoved = true
				break
			end
			local copy = visual.part
			copy.Color = source.Color
			copy.Transparency = source.Transparency
			copy.Size = source.Size
			copy.CFrame = wobble * pivot:ToObjectSpace(source.CFrame)
			if source.Name == "Mouth" or source.Name == "Tongue" then
				copy.Size *= Vector3.new(1, 1 - 0.75 * bite, 1)
			end
			copy.Parent = workspace
		end
		if sourceRemoved then
			break
		end
		elapsed += RunService.RenderStepped:Wait()
	end

	for source, visual in copies do
		if source.Parent then
			source.LocalTransparencyModifier = visual.transparency
		end
		visual.part:Destroy()
	end
	if
		highlightEnabled ~= nil
		and highlight
		and highlight.Parent
		and highlight:IsA("Highlight")
	then
		highlight.Enabled = highlightEnabled
	end
	reacting[blob] = nil
end

function FoodFx.Init()
	local remote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "FoodFx"),
		RemoteNames.FoodThrown,
		"FoodFx"
	)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	remote.OnClientEvent:Connect(function(thrower: any, owner: any, foodId: any)
		if
			typeof(thrower) ~= "Instance"
			or not thrower:IsA("Player")
			or typeof(owner) ~= "Instance"
			or not owner:IsA("Player")
			or typeof(foodId) ~= "string"
		then
			return
		end
		local blob, mouth = FoodFx.FindBlob(owner.UserId)
		local character = thrower.Character
		local hand = character
			and (
				character:FindFirstChild("RightHand")
				or character:FindFirstChild("Right Arm")
				or character:FindFirstChild("HumanoidRootPart")
			)
		local template = foodTemplate(foodId)
		if not blob or not mouth or not hand or not hand:IsA("BasePart") or not template then
			return
		end

		local food = template:Clone()
		local scale = 1
		local blobScale = blob:GetAttribute("Scale")
		if typeof(blobScale) == "number" then
			scale *= math.clamp(blobScale, 1, 3)
		end
		if thrower == Players.LocalPlayer and thrower == owner then
			local endsAt = thrower:GetAttribute("SnackStormEndsAt")
			if typeof(endsAt) == "number" and workspace:GetServerTimeNow() < endsAt then
				scale *= Config.SnackStormMassMultiplier
			end
		end
		if scale ~= 1 then
			food:ScaleTo(scale)
		end
		local start = hand.Position
		local height: number? = nil
		local elapsed = 0
		food:PivotTo(CFrame.new(start))
		food.Parent = workspace
		while elapsed < 0.38 and mouth:IsDescendantOf(workspace) do
			local ok, mouthPosition = pcall(function()
				return mouth.Position
			end)
			if not ok then
				break
			end
			local arcHeight = height or math.clamp((mouthPosition - start).Magnitude * 0.25, 2, 12)
			height = arcHeight
			local progress = elapsed / 0.38
			local position = start:Lerp(mouthPosition, progress)
				+ Vector3.yAxis * (4 * arcHeight * progress * (1 - progress))
			-- A gentle tumble: mostly a spin, with a small wobble.
			food:PivotTo(
				CFrame.new(position)
					* CFrame.Angles(
						math.sin(progress * 6) * 0.35,
						progress * 9,
						math.cos(progress * 5) * 0.2
					)
			)
			elapsed += RunService.RenderStepped:Wait()
		end
		food:Destroy()
		if mouth:IsDescendantOf(workspace) then
			chomp(blob)
		end
	end)
end

return table.freeze(FoodFx)
