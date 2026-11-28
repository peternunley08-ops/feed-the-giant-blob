--!strict

local Startup = require(script.Parent.Startup)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

local BlobLife = require(script.Parent.BlobLife)
local SoundFx = require(script.Parent.SoundFx)

local FoodFx = {}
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
		local style = styles[foodId]
		if not blob or not mouth or not hand or not hand:IsA("BasePart") or not style then
			return
		end

		if thrower == Players.LocalPlayer then
			-- Manual throws whoosh on click; this covers the server's auto-thrower.
			-- The quiet window stays shorter than the arm cooldown so fast arms
			-- still whoosh on every auto-throw.
			local level = thrower:GetAttribute("ArmLevel")
			local cooldown = Config.ArmCooldowns[if typeof(level) == "number" then level else 1]
				or Config.ArmCooldowns[1]
			SoundFx.PlayIfQuiet("Throw", math.min(Config.BlobLife.FlightDuration, cooldown * 0.8))
		end

		local food = Instance.new("Part")
		makeVisual(food)
		food.Color, food.Size, food.Shape = style.color, style.size, style.shape
		local blobScale = blob:GetAttribute("Scale")
		if typeof(blobScale) == "number" then
			food.Size *= math.clamp(blobScale, 1, 3)
		end
		if thrower == Players.LocalPlayer and thrower == owner then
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
		local duration = Config.BlobLife.FlightDuration
		while elapsed < duration and mouth:IsDescendantOf(workspace) do
			local mouthPosition = BlobLife.MouthPosition(blob, mouth)
			local arcHeight = height or math.clamp((mouthPosition - start).Magnitude * 0.25, 2, 12)
			height = arcHeight
			local progress = elapsed / duration
			local position = start:Lerp(mouthPosition, progress)
				+ Vector3.yAxis * (4 * arcHeight * progress * (1 - progress))
			food.CFrame = CFrame.new(position) * CFrame.Angles(progress * 8, progress * 5, 0)
			BlobLife.Flight(blob, food, progress)
			elapsed += RunService.RenderStepped:Wait()
		end
		local arrived = mouth:IsDescendantOf(workspace)
		BlobLife.Land(blob, food, arrived)
		if arrived then
			SoundFx.Chomp(mouth.Position, owner == Players.LocalPlayer)
		end
		food:Destroy()
	end)
end

return table.freeze(FoodFx)
