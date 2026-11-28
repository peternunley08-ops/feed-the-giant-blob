--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Feeding = {}
local foodThrown =
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.FoodThrown) :: RemoteEvent
local lastThrow: { [Player]: number } = {}
local checkingAutoThrow: { [Player]: boolean } = {}
local aimThreshold = math.cos(math.rad(Config.AimConeDegrees))

local function syncAttributes(player: Player)
	local data = PlayerData.Get(player)
	if data then
		player:SetAttribute("FoodLevel", data.FoodLevel)
		player:SetAttribute("ArmLevel", data.ArmLevel)
		player:SetAttribute("AutoThrow", data.AutoThrow)
	end
end

local function findBlob(owner: Player): (BasePart?, Model?)
	local map = workspace:FindFirstChild("Map")
	for _, plot in CollectionService:GetTagged("Plot") do
		if map and plot:IsA("Model") and plot:IsDescendantOf(map) then
			local blob = plot:FindFirstChild("Blob")
			if blob and blob:IsA("Model") and blob:GetAttribute("OwnerUserId") == owner.UserId then
				local mouth = blob:FindFirstChild("Mouth")
				if mouth and mouth:IsA("BasePart") then
					return mouth, plot
				end
			end
		end
	end
	return nil, nil
end

local function onPlot(character: Model, root: BasePart, plot: Model): boolean
	local pad = plot:FindFirstChild("Pad")
	if not pad or not pad:IsA("BasePart") then
		return false
	end

	local bounds, size = character:GetBoundingBox()
	local bottom = bounds.Position.Y - size.Y / 2
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local result = workspace:Raycast(
		root.Position,
		Vector3.yAxis * (bottom - root.Position.Y - pad.Size.Y),
		params
	)
	return result ~= nil and result.Instance == pad
end

local function cooldownReady(
	player: Player,
	data: PlayerData.Data,
	now: number,
	auto: boolean
): boolean
	local cooldown = Config.ArmCooldowns[data.ArmLevel]
	local tolerance = if auto then 0 else Config.CooldownTolerance
	return cooldown ~= nil and now - (lastThrow[player] or -math.huge) + tolerance >= cooldown
end

local function throw(player: Player, owner: Player, aim: Vector3?, auto: boolean)
	local data = PlayerData.Get(player)
	if not data or not cooldownReady(player, data, os.clock(), auto) then
		return
	end

	-- An uncached pass lookup can yield. Read gameplay state again before awarding anything.
	local doubleCoins = Purchases.OwnsPass(player, PurchaseConfig.Passes.DoubleCoins)
	data = PlayerData.Get(player)
	local now = os.clock()
	if
		player.Parent ~= Players
		or owner.Parent ~= Players
		or not data
		or not PlayerData.Get(owner)
	then
		return
	end
	if not cooldownReady(player, data, now, auto) or (auto and not data.AutoThrow) then
		return
	end

	local food = Config.Foods[data.FoodLevel]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local mouth, plot = findBlob(owner)
	if
		not food
		or not character
		or not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or not mouth
		or not plot
	then
		return
	end
	if
		auto
		and Config.AutoThrowRequiresOnPlot
		and (humanoid.FloorMaterial == Enum.Material.Air or not onPlot(character, root, plot))
	then
		return
	end

	local offset = mouth.Position - root.Position
	local distance = offset.Magnitude
	if not (distance <= Config.FeedRange and distance > 0) then
		return
	end
	if aim and not (aim.Unit:Dot(offset.Unit) >= aimThreshold) then
		return
	end

	local mass = food.Mass
	local coins = math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier))
	if owner ~= player then
		coins *= Config.HelperCoinShare
	elseif data.SnackStormEndsAt > os.time() then
		mass *= Config.SnackStormMassMultiplier
	end
	coins = math.round(coins)
	if doubleCoins then
		coins *= 2
	end

	-- Manual and automatic throws share this per-player throttle, including for visuals.
	lastThrow[player] = now
	Blobs.AddMass(owner, mass)
	PlayerData.AddCash(player, coins)
	foodThrown:FireAllClients(player, owner, food.Id)
end

local function buyUpgrade(player: Player, field: "FoodLevel" | "ArmLevel")
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local nextLevel = data[field] + 1
	local food = Config.Foods[nextLevel]
	local cost = if field == "FoodLevel" then (food and food.Cost) else Config.ArmCosts[nextLevel]
	if cost and data.Cash >= cost and PlayerData.AddCash(player, -cost) then
		data[field] = nextLevel
		player:SetAttribute(field, nextLevel)
	end
end

local function noArguments(...: any): boolean
	return select("#", ...) == 0
end

function Feeding.Init()
	RemoteGuard.On(RemoteNames.Throw, 6, function(ownerUserId: any, aim: any, ...: any)
		return noArguments(...)
			and typeof(ownerUserId) == "number"
			and ownerUserId % 1 == 0
			and typeof(aim) == "Vector3"
			and math.abs(aim.Magnitude - 1) <= math.sqrt(2 ^ -23)
	end, function(player: Player, ownerUserId: number, aim: Vector3)
		for _, owner in Players:GetPlayers() do
			if owner.UserId == ownerUserId then
				throw(player, owner, aim, false)
				return
			end
		end
	end)
	RemoteGuard.On(RemoteNames.BuyFood, 2, noArguments, function(player: Player)
		buyUpgrade(player, "FoodLevel")
	end)
	RemoteGuard.On(RemoteNames.BuyArm, 2, noArguments, function(player: Player)
		buyUpgrade(player, "ArmLevel")
	end)
	RemoteGuard.On(RemoteNames.SetAutoThrow, 1, function(enabled: any, ...: any)
		return typeof(enabled) == "boolean" and noArguments(...)
	end, function(player: Player, enabled: boolean)
		local data = PlayerData.Get(player)
		if data then
			data.AutoThrow = enabled
			player:SetAttribute("AutoThrow", enabled)
		end
	end)

	PlayerData.CashChanged:Connect(syncAttributes)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastThrow[player] = nil
		checkingAutoThrow[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		syncAttributes(player)
	end

	local autoPass = PurchaseConfig.Passes.AutoThrower
	if autoPass == 0 then
		return
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local data = PlayerData.Get(player)
			if
				data
				and data.AutoThrow
				and not checkingAutoThrow[player]
				and cooldownReady(player, data, now, true)
			then
				checkingAutoThrow[player] = true
				task.spawn(function()
					if Purchases.OwnsPass(player, autoPass) then
						throw(player, player, nil, true)
					end
					checkingAutoThrow[player] = nil
				end)
			end
		end
	end)
end

return table.freeze(Feeding)
