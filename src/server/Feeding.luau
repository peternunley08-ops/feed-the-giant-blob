--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SafeTick = require(script.Parent.SafeTick)
local BonusSources = require(script.Parent.BonusSources)
local Friends = require(script.Parent.Friends)
local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local FeedMath = require(ReplicatedStorage.Shared.FeedMath)
local FeedTimingMath = require(ReplicatedStorage.Shared.FeedTimingMath)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Blobs = require(script.Parent.Blobs)
local Weather = require(script.Parent.Weather)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local RemoteGuard = require(script.Parent.RemoteGuard)
local SnackStand = require(script.Parent.SnackStand)

local Nibblet = require(script.Parent.Nibblet)
local GreatGloop = require(script.Parent.GreatGloop)
local TaskBoard = require(script.Parent.TaskBoard)
local VillageTree = require(script.Parent.VillageTree)
local BlobPass = require(script.Parent.BlobPass)

local Feeding = {}
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local foodThrown = remotes:WaitForChild(RemoteNames.FoodThrown) :: RemoteEvent
local gloopFed = remotes:WaitForChild(RemoteNames.GloopFed) :: RemoteEvent
local lastThrow: { [Player]: number } = {}
local combo: { [Player]: number } = {}
local lastHitAt: { [Player]: number } = {}
local checkingAutoThrow: { [Player]: boolean } = {}
local autoThrowRetryAt: { [Player]: number } = {}
local pendingEnable: { [Player]: {} } = {}
local autoPass = PurchaseConfig.Passes.AutoThrower
local aimThreshold = math.cos(math.rad(Config.AimConeDegrees))
local biteRandom = Random.new()

local function rollSuperBite(): boolean
	return Config.Dopamine.Enabled and biteRandom:NextNumber() < Config.Dopamine.CritChance
end

local function syncAttributes(player: Player)
	local data = PlayerData.Get(player)
	if data then
		player:SetAttribute("FoodLevel", data.FoodLevel)
		player:SetAttribute("ArmLevel", data.ArmLevel)
		player:SetAttribute("AutoThrow", data.AutoThrow)
		player:SetAttribute("YumCombo", combo[player] or 0)
	end
end

local function resetCombo(player: Player)
	lastHitAt[player] = nil
	if (combo[player] or 0) ~= 0 or player:GetAttribute("YumCombo") ~= 0 then
		combo[player] = 0
		if player.Parent == Players then
			player:SetAttribute("YumCombo", 0)
		end
	end
end

local function comboWindow(data: PlayerData.Data): number
	local cooldown = Config.ArmCooldowns[data.ArmLevel] or Config.ArmCooldowns[1]
	return cooldown * Config.YumComboWindowMultiplier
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
	return cooldown ~= nil
		and now - (lastThrow[player] or -math.huge) + tolerance
			>= Weather.EffectiveCooldown(cooldown)
end

local function validTarget(
	player: Player,
	owner: Player,
	aim: Vector3?,
	auto: boolean
): (boolean, Model?)
	if Blobs.IsRebirthing(player) or Blobs.IsRebirthing(owner) then
		return false, nil
	end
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
		return false, nil
	end
	if
		auto
		and Config.AutoThrowRequiresOnPlot
		and (humanoid.FloorMaterial == Enum.Material.Air or not onPlot(character, root, plot))
	then
		return false, nil
	end

	local blob = mouth.Parent
	local body = blob and blob:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then
		return false, nil
	end
	local offset = mouth.Position - root.Position
	local distance = offset.Magnitude
	-- Reach counts from the blob's surface: the mouth rises and moves out as it grows (#280).
	local blobValid = FeedMath.NearBody(root.Position, body, Config.FeedRange)
		and distance > 0
		and (not aim or aim.Unit:Dot(offset.Unit) >= aimThreshold)
	if aim and not auto then
		local aimUnit = aim.Unit
		local blobDepth = if blobValid then offset:Dot(aimUnit) else nil
		local nibblet = Nibblet.FindHitTarget(root.Position, aimUnit, Config.FeedRange, blobDepth)
		if nibblet then
			return true, nibblet
		end
	end
	return blobValid, nil
end

local function markBlobFed(owner: Player)
	local mouth = findBlob(owner)
	local blob = mouth and mouth.Parent
	if blob and blob:IsA("Model") then
		blob:SetAttribute("LastFedAt", workspace:GetServerTimeNow())
	end
end

-- One manual hit: the Yum Combo goes up if it came inside the combo window.
local function bumpCombo(player: Player, cooldown: number, now: number): number
	local window = cooldown * Config.YumComboWindowMultiplier
	local previousHit = lastHitAt[player]
	local nextCombo = if previousHit and now - previousHit <= window
		then (combo[player] or 0) + 1
		else 1
	combo[player] = nextCombo
	lastHitAt[player] = now
	player:SetAttribute("YumCombo", nextCombo)
	return Bonuses.ComboMultiplier(nextCombo)
end

local function throw(player: Player, owner: Player, aim: Vector3?, auto: boolean): boolean
	local data = PlayerData.Get(player)
	if
		not data
		or not cooldownReady(player, data, os.clock(), auto)
		or (auto and not data.AutoThrow)
	then
		return false
	end
	if not validTarget(player, owner, aim, auto) then
		if not auto then
			resetCombo(player)
		end
		return false
	end

	-- An uncached lookup can yield, so validate again before committing the throw.
	local receivedAt = workspace:GetServerTimeNow()
	local doublePass = PurchaseConfig.Passes.DoubleCoins
	local doubleCoins = doublePass ~= 0 and Purchases.OwnsPass(player, doublePass)
	data = PlayerData.Get(player)
	local now = os.clock()
	local targetValid, nibblet = validTarget(player, owner, aim, auto)
	if
		player.Parent ~= Players
		or owner.Parent ~= Players
		or not data
		or not PlayerData.Get(owner)
		or not cooldownReady(player, data, now, auto)
		or (auto and not data.AutoThrow)
	then
		return false
	end
	if not targetValid then
		if not auto then
			resetCombo(player)
		end
		return false
	end

	local food = Config.Foods[data.FoodLevel]
	local cooldown = Config.ArmCooldowns[data.ArmLevel]
	if not food or not cooldown then
		return false
	end

	if nibblet then
		if Nibblet.OnHit(player, nibblet) then
			lastThrow[player] = math.max(
				now,
				(lastThrow[player] or -math.huge) + Weather.EffectiveCooldown(cooldown)
			)
			if not auto then
				VillageTree.OnThrow(player)
			end
			return true
		end
		return false
	end

	local comboMultiplier = 1
	if not auto then
		comboMultiplier = bumpCombo(player, cooldown, now)
	end

	local frenzyMultiplier, buddyBonus = updateFrenzy(owner, now, if auto then nil else player)
	local isOwner = owner == player
	local share = if isOwner
		then 1
		elseif Friends.AreFriends(owner, player) then Config.BuddyHelperShare
		else Config.HelperCoinShare
	local snackMass, snackCoins, snackName = SnackStand.ConsumeThrowMultipliers(player, auto)
	local crit = rollSuperBite()
	-- Every growth and coin bonus (including Super Bite) is combined and capped in one place: Bonuses.
	local bonuses = BonusSources.Throw(data, {
		thrower = player,
		isOwner = isOwner,
		isAuto = auto,
		combo = comboMultiplier,
		frenzy = if auto then 1 else frenzyMultiplier,
		buddyBonus = buddyBonus,
		doubleCoins = doubleCoins,
		snackMass = snackMass,
		snackMassName = snackName,
		snackCoins = snackCoins,
		nibblet = Nibblet.GrowthMultiplier(owner),
		superBite = if crit then Config.Dopamine.CritGrowth else 1,
	})
	local mass = Bonuses.ApplyGrowth(food.Mass, bonuses)
	local baseCoins = math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier))
	local coins = Bonuses.ApplyCoins(baseCoins, share, bonuses)

	-- Manual and automatic throws share this per-player throttle, including for visuals.
	lastThrow[player] =
		math.max(now, (lastThrow[player] or -math.huge) + Weather.EffectiveCooldown(cooldown))
	local previousMass = data.Mass
	Blobs.AddMass(owner, mass)
	local bonus = FeedTimingMath.Bonus(
		receivedAt,
		if isOwner and not auto then player:GetNetworkPing() else 0,
		isOwner,
		auto,
		data.Mass > previousMass
	)
	coins += bonus
	markBlobFed(owner)
	local credited = PlayerData.AddCash(player, coins)
	-- Argument four belongs to Baby Helper throws. These are results of this exact bite.
	foodThrown:FireAllClients(player, owner, food.Id, nil, {
		hits = if auto then 0 else combo[player],
		coins = if credited then coins else 0,
		perfect = credited and bonus > 0,
		crit = crit,
	})
	if not auto then
		VillageTree.OnThrow(player)
		TaskBoard.OnFeed(player)
		BlobPass.OnThrow(player)
	end
	return true
end

-- A throw at the Great Gloop (issue #80). Manual only, so AFK auto-throwers never help.
-- The server checks: awake, alive, within Config.GreatGloop.Range of the mouth, aimed at it
-- and on the shared arm cooldown. Fill = food mass x Yum Combo (and Super Bite), capped in
-- Bonuses; no coins per throw (the Gloop pays its helpers at the end).
local function throwAtGloop(player: Player, aim: Vector3): boolean
	local data = PlayerData.Get(player)
	local now = os.clock()
	if
		not data
		or not GreatGloop.IsAwake()
		or Blobs.IsRebirthing(player)
		or not cooldownReady(player, data, now, false)
	then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local mouth = GreatGloop.Mouth()
	if
		not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or not mouth
	then
		return false
	end
	local offset = mouth.Position - root.Position
	local distance = offset.Magnitude
	if
		distance <= 0
		or distance > Config.GreatGloop.Range
		or aim.Unit:Dot(offset.Unit) < aimThreshold
	then
		resetCombo(player)
		return false
	end
	local food = Config.Foods[data.FoodLevel]
	local cooldown = Config.ArmCooldowns[data.ArmLevel]
	if not food or not cooldown then
		return false
	end
	local comboMultiplier = bumpCombo(player, cooldown, now)
	lastThrow[player] =
		math.max(now, (lastThrow[player] or -math.huge) + Weather.EffectiveCooldown(cooldown))
	local crit = rollSuperBite()
	local gloopBonuses: { Bonuses.Entry } = {}
	Bonuses.Add(gloopBonuses, "growth", "Yum Combo", comboMultiplier, "multiply")
	if crit then
		Bonuses.Add(gloopBonuses, "growth", "Super Bite", Config.Dopamine.CritGrowth, "multiply")
	end
	local mass = Bonuses.ApplyGrowth(food.Mass, gloopBonuses)
	if not GreatGloop.Feed(player, mass) then
		return false
	end
	VillageTree.OnThrow(player)
	BlobPass.OnThrow(player)
	gloopFed:FireAllClients(player, food.Id, combo[player], crit)
	return true
end

local function buyUpgrade(player: Player, field: "FoodLevel" | "ArmLevel")
	local data = PlayerData.Get(player)
	if not data or Blobs.IsRebirthing(player) then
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
			SafeTick.Run("Feeding", function()
				local now = os.clock()
				for owner in frenzyFeeders do
					updateFrenzy(owner, now, nil)
				end
			end)
		end
	end)

	RemoteGuard.On(RemoteNames.Throw, 6, function(ownerUserId: any, aim: any, ...: any)
		return noArguments(...)
			and typeof(ownerUserId) == "number"
			and ownerUserId % 1 == 0
			and typeof(aim) == "Vector3"
			and math.abs(aim.Magnitude - 1) <= math.sqrt(2 ^ -23)
	end, function(player: Player, ownerUserId: number, aim: Vector3)
		if ownerUserId == Config.GreatGloop.TargetId then
			throwAtGloop(player, aim)
			return
		end
		for _, owner in Players:GetPlayers() do
			if owner.UserId == ownerUserId then
				throw(player, owner, aim, false)
				return
			end
		end
		resetCombo(player)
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
		combo[player] = nil
		lastHitAt[player] = nil
		autoThrowRetryAt[player] = nil
		pendingEnable[player] = nil
		checkingAutoThrow[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		syncAttributes(player)
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, hitAt in lastHitAt do
			local data = PlayerData.Get(player)
			if not data or now - hitAt > comboWindow(data) then
				resetCombo(player)
			end
		end
	end)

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
