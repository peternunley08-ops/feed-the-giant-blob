--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Friends = require(script.Parent.Friends)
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
local autoThrowRetryAt: { [Player]: number } = {}
local pendingEnable: { [Player]: {} } = {}
local autoPass = PurchaseConfig.Passes.AutoThrower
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

local frenzyFeeders: { [Player]: { [Player]: number } } = {}

local function updateFrenzy(owner: Player, now: number, thrower: Player?): (number, number)
	local feeders = frenzyFeeders[owner] or {}
	if thrower then
		feeders[thrower] = now
		frenzyFeeders[owner] = feeders
	end
	local feederIds: { number } = {}
	local friendCount = 0
	for feeder, lastAt in feeders do
		if now - lastAt > Config.FrenzyWindowSeconds then
			feeders[feeder] = nil
		else
			table.insert(feederIds, feeder.UserId)
			if Friends.AreFriends(owner, feeder) then
				friendCount += 1
			end
		end
	end
	local count = #feederIds
	if count == 0 then
		frenzyFeeders[owner] = nil
	end
	local multipliers = Config.FrenzyMultipliers
	local multiplier = multipliers[math.clamp(count, 1, #multipliers)]
	local bonus = math.min(friendCount * Config.BuddyCoinBonus, Config.BuddyCoinBonusMax)
	local mouth = findBlob(owner)
	local blob = mouth and mouth.Parent
	if blob then
		table.sort(feederIds)
		blob:SetAttribute("FrenzyFeederIds", table.concat(feederIds, ","))
		blob:SetAttribute("BuddyBonusPercent", math.round(bonus * 100))
		blob:SetAttribute("FrenzyMultiplier", multiplier)
		blob:SetAttribute("FrenzyFeeders", count)
	end
	return multiplier, bonus
end

local function onPlot(character: Model, root: BasePart, plot: Model): boolean
	local bounds, size = character:GetBoundingBox()
	local bottom = bounds.Position.Y - size.Y / 2
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local result =
		workspace:Raycast(root.Position, Vector3.yAxis * (bottom - root.Position.Y - 1), params)
	return result ~= nil
		and result.Instance:IsA("BasePart")
		and result.Instance:IsDescendantOf(plot)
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

local function validTarget(player: Player, owner: Player, aim: Vector3?, auto: boolean): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local mouth, plot = findBlob(owner)
	if
		not character
		or not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or not mouth
		or not plot
	then
		return false
	end
	if
		auto
		and Config.AutoThrowRequiresOnPlot
		and (humanoid.FloorMaterial == Enum.Material.Air or not onPlot(character, root, plot))
	then
		return false
	end

	local offset = mouth.Position - root.Position
	local distance = offset.Magnitude
	if not (distance <= Config.FeedRange and distance > 0) then
		return false
	end
	if aim and not (aim.Unit:Dot(offset.Unit) >= aimThreshold) then
		return false
	end

	return true
end

local function throw(player: Player, owner: Player, aim: Vector3?, auto: boolean): boolean
	local data = PlayerData.Get(player)
	if
		not data
		or not cooldownReady(player, data, os.clock(), auto)
		or (auto and not data.AutoThrow)
		or not validTarget(player, owner, aim, auto)
	then
		return false
	end

	-- An uncached lookup can yield, so validate again before committing the throw.
	local doublePass = PurchaseConfig.Passes.DoubleCoins
	local doubleCoins = doublePass ~= 0 and Purchases.OwnsPass(player, doublePass)
	data = PlayerData.Get(player)
	local now = os.clock()
	if
		player.Parent ~= Players
		or owner.Parent ~= Players
		or not data
		or not PlayerData.Get(owner)
		or not cooldownReady(player, data, now, auto)
		or (auto and not data.AutoThrow)
		or not validTarget(player, owner, aim, auto)
	then
		return false
	end

	local food = Config.Foods[data.FoodLevel]
	local cooldown = Config.ArmCooldowns[data.ArmLevel]
	if not food or not cooldown then
		return false
	end

	local mass = food.Mass
	local coins = math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier))
	local multiplier, buddyBonus = updateFrenzy(owner, now, if auto then nil else player)
	coins *= 1 + buddyBonus
	if owner ~= player then
		coins *= if Friends.AreFriends(owner, player)
			then Config.BuddyHelperShare
			else Config.HelperCoinShare
	elseif data.SnackStormEndsAt > workspace:GetServerTimeNow() then
		mass *= Config.SnackStormMassMultiplier
	end
	coins = math.round(coins)
	if doubleCoins then
		coins *= 2
	end

	if not auto then
		mass *= multiplier
	end

	-- Manual and automatic throws share this per-player throttle, including for visuals.
	lastThrow[player] = math.max(now, (lastThrow[player] or -math.huge) + cooldown)
	Blobs.AddMass(owner, mass)
	PlayerData.AddCash(player, coins)
	foodThrown:FireAllClients(player, owner, food.Id)
	return true
end

local function buyUpgrade(player: Player, field: "FoodLevel" | "ArmLevel")
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local nextLevel = (if field == "FoodLevel" then data.FoodLevel else data.ArmLevel) + 1
	local food = Config.Foods[nextLevel]
	local cost = if field == "FoodLevel" then (food and food.Cost) else Config.ArmCosts[nextLevel]
	if cost and data.Cash >= cost and PlayerData.AddCash(player, -cost) then
		if field == "FoodLevel" then
			data.FoodLevel = nextLevel
		else
			data.ArmLevel = nextLevel
		end
		player:SetAttribute(field, nextLevel)
	end
end

local function noArguments(...: any): boolean
	return select("#", ...) == 0
end

function Feeding.Init()
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for owner in frenzyFeeders do
				updateFrenzy(owner, now, nil)
			end
		end
	end)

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
		-- A disable request invalidates any enable lookup still in progress.
		if enabled then
			if autoPass == 0 or pendingEnable[player] then
				return
			end
			local request = {}
			pendingEnable[player] = request
			local ownsPass = Purchases.OwnsPass(player, autoPass)
			if pendingEnable[player] ~= request then
				return
			end
			pendingEnable[player] = nil
			if not ownsPass then
				return
			end
		else
			pendingEnable[player] = nil
		end
		local data = PlayerData.Get(player)
		if data then
			data.AutoThrow = enabled
			player:SetAttribute("AutoThrow", enabled)
		end
	end)

	PlayerData.CashChanged:Connect(syncAttributes)
	Players.PlayerRemoving:Connect(function(player: Player)
		frenzyFeeders[player] = nil
		for owner, feeders in frenzyFeeders do
			if feeders[player] then
				feeders[player] = nil
				updateFrenzy(owner, os.clock(), nil)
			end
		end
		lastThrow[player] = nil
		autoThrowRetryAt[player] = nil
		pendingEnable[player] = nil
		checkingAutoThrow[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		syncAttributes(player)
	end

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
				and now >= (autoThrowRetryAt[player] or 0)
				and cooldownReady(player, data, now, true)
				and validTarget(player, player, nil, true)
			then
				checkingAutoThrow[player] = true
				task.spawn(function()
					local ok, result = pcall(function()
						return Purchases.OwnsPass(player, autoPass)
							and throw(player, player, nil, true)
					end)
					checkingAutoThrow[player] = nil
					if player.Parent == Players and (not ok or not result) then
						autoThrowRetryAt[player] = os.clock() + 1
					end
					if not ok then
						warn(result)
					end
				end)
			end
		end
	end)
end

return table.freeze(Feeding)
