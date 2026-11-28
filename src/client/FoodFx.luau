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
local styles: { [string]: { color: Color3, size: Vector3, shape: Enum.PartType } } = {
	Apple = {
		color = Color3.fromRGB(235, 65, 62),
		size = Vector3.new(1, 1, 1),
		shape = Enum.PartType.Ball,
	},
	Burger = {
		color = Color3.fromRGB(195, 124, 55),
		size = Vector3.new(1, 0.55, 1),
		shape = Enum.PartType.Block,
	},
	Pizza = {
		color = Color3.fromRGB(255, 195, 67),
		size = Vector3.new(1, 0.2, 0.8),
		shape = Enum.PartType.Wedge,
	},
	Cake = {
		color = Color3.fromRGB(255, 137, 184),
		size = Vector3.new(0.85, 0.7, 0.85),
		shape = Enum.PartType.Block,
	},
	["Rainbow Donut"] = {
		color = Color3.fromRGB(157, 95, 255),
		size = Vector3.new(1, 0.4, 1),
		shape = Enum.PartType.Cylinder,
	},
	["Galaxy Sundae"] = {
		color = Color3.fromRGB(70, 154, 255),
		size = Vector3.new(0.75, 1, 0.75),
		shape = Enum.PartType.Block,
	},
}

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

local function makeVisual(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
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
	remote.OnClientEvent:Connect(function(thrower: any, owner: any, foodId: any, babyId: any)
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
		if typeof(babyId) == "string" then
			for _, child in workspace:GetChildren() do
				if
					child:IsA("BasePart")
					and child.Name == "BabyHelper"
					and child:GetAttribute("OwnerUserId") == owner.UserId
					and child:GetAttribute("BabyInstanceId") == babyId
				then
					hand = child
					break
				end
			end
			if not hand or hand.Name ~= "BabyHelper" then
				return
			end
		end
		local style = styles[foodId]
		if not blob or not mouth or not hand or not hand:IsA("BasePart") or not style then
			return
		end

		local food = Instance.new("Part")
		makeVisual(food)
		food.Color, food.Size, food.Shape = style.color, style.size, style.shape
		if babyId ~= nil then
			food.Size *= 0.45
		end
		local blobScale = blob:GetAttribute("Scale")
		if typeof(blobScale) == "number" and babyId == nil then
			food.Size *= math.clamp(blobScale, 1, 3)
		end
		if babyId == nil and thrower == Players.LocalPlayer and thrower == owner then
			local endsAt = thrower:GetAttribute("SnackStormEndsAt")
			if typeof(endsAt) == "number" and workspace:GetServerTimeNow() < endsAt then
				food.Size *= Config.SnackStormMassMultiplier
			end
		end
		food.Material = Enum.Material.Neon
		local start = hand.Position
		local height: number? = nil
		local elapsed = 0
		food.Position = start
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
			food.CFrame = CFrame.new(position) * CFrame.Angles(progress * 8, progress * 5, 0)
			elapsed += RunService.RenderStepped:Wait()
		end
		food:Destroy()
		if mouth:IsDescendantOf(workspace) then
			chomp(blob)
		end
	end)
end

return table.freeze(FoodFx)
