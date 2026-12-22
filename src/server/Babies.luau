--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BabyDress = require(ReplicatedStorage.Shared.BabyDress)
local BabyMath = require(ReplicatedStorage.Shared.BabyMath)
local Config = require(ReplicatedStorage.Shared.Config)
local MythicGoals = require(ReplicatedStorage.Shared.MythicGoals)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

export type EggEntry = PlayerData.EggEntry
export type BabyEntry = PlayerData.BabyEntry

local Babies = {}
local rng = Random.new()

type Helper = {
	id: string,
	rarity: typeof(Config.BabyRarities[1]),
	deadline: number?,
}
local activeHelpers: { [Player]: { Helper } } = {}
local pendingHelpers: { [Player]: { Helper } } = {}

local function refreshHelpers(player: Player, data: PlayerData.Data)
	local previous = activeHelpers[player] or {}
	local helpers: { Helper } = {}
	local ownedById: { [string]: BabyEntry } = {}
	for _, baby in data.Babies do
		ownedById[baby.InstanceId] = baby
	end
	for _, id in data.EquippedBabies do
		local existing: Helper? = nil
		for _, helper in previous do
			if helper.id == id then
				existing = helper
				break
			end
		end
		if existing then
			table.insert(helpers, existing)
			continue
		end
		local baby = ownedById[id]
		if baby then
			local rarity = BabyMath.GetRarity(baby.Rarity)
			if rarity then
				table.insert(helpers, { id = id, rarity = rarity })
			end
		end
	end
	if RunService:IsStudio() then
		assert(#helpers == #data.EquippedBabies, "Every equipped baby needs a resolved helper")
	end
	-- Commit the lineup on Heartbeat so edits between ticks preserve existing timers.
	pendingHelpers[player] = helpers
end

local function validTimestamp(value: any): boolean
	return type(value) == "number" and value > 0 and value % 1 == 0
end

local function validBaby(entry: any): boolean
	if type(entry) ~= "table" or type(entry.BabyId) ~= "string" then
		return false
	end
	local rarity = BabyMath.FindBaby(entry.BabyId)
	return rarity ~= nil and entry.Rarity == rarity.Id
end

local function syncJson(player: Player, attribute: string, value: any)
	local ok, json = pcall(HttpService.JSONEncode, HttpService, value)
	if ok then
		player:SetAttribute(attribute, json)
	else
		warn("Could not encode " .. attribute)
	end
end

local function sync(player: Player, data: PlayerData.Data)
	syncJson(player, "EggsJson", data.Eggs)
	syncJson(player, "BabiesJson", data.Babies)
	syncJson(player, "EquippedBabiesJson", data.EquippedBabies)
	syncJson(player, "BabyOutfitsJson", data.BabyOutfits)
	player:SetAttribute("BabyTeamPower", BabyMath.TeamPower(data.Babies, data.EquippedBabies))
end

-- Babies wear the Wardrobe hats their owner has: free ones, or ones in Cosmetics.
local function hatOwner(data: PlayerData.Data): (string) -> boolean
	return function(id: string): boolean
		for _, hat in Config.Wardrobe.Hats do
			if hat.Id == id then
				return hat.Free == true or data.Cosmetics[id] == true
			end
		end
		return false
	end
end

local function findOwned(data: PlayerData.Data, id: string): BabyEntry?
	for _, baby in data.Babies do
		if baby.InstanceId == id then
			return baby
		end
	end
	return nil
end

local function slotCount(player: Player): number
	local data = PlayerData.Get(player)
	if not data then
		return Config.BabySlots
	end
	local dexRows = 0
	if typeof(data.DexClaimedRows) == "table" then
		for _ in data.DexClaimedRows do
			dexRows += 1
		end
	end
	return BabyMath.SlotCount(data.BigBangs, dexRows)
end

local checkMythic: (Player, PlayerData.Data) -> ()

local function goldenAllowed(player: Player): boolean
	local allowed = BabyMath.PaidRandomAllowed(
		pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	)
	if player.Parent == Players then
		player:SetAttribute("GoldenEggAllowed", allowed)
	end
	return allowed
end

local function load(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local eggs: { EggEntry } = {}
	local eggIds: { [string]: boolean } = {}
	local now = os.time()
	for _, egg in ipairs(if type(data.Eggs) == "table" then data.Eggs else {}) do
		if #eggs == Config.MaxPendingEggs then
			break
		end
		if
			validBaby(egg)
			and type(egg.Id) == "string"
			and egg.Id ~= ""
			and not eggIds[egg.Id]
			and validTimestamp(egg.DropAt)
			and validTimestamp(egg.HatchAt)
			and egg.DropAt <= now
			and egg.HatchAt >= egg.DropAt
		then
			eggIds[egg.Id] = true
			table.insert(eggs, {
				Id = egg.Id,
				DropAt = egg.DropAt,
				HatchAt = egg.HatchAt,
				Rarity = egg.Rarity,
				BabyId = egg.BabyId,
			})
		end
	end

	local owned: { BabyEntry } = {}
	local ownedIds: { [string]: boolean } = {}
	for _, baby in ipairs(if type(data.Babies) == "table" then data.Babies else {}) do
		if
			validBaby(baby)
			and type(baby.InstanceId) == "string"
			and baby.InstanceId ~= ""
			and not ownedIds[baby.InstanceId]
		then
			ownedIds[baby.InstanceId] = true
			table.insert(owned, {
				InstanceId = baby.InstanceId,
				Rarity = baby.Rarity,
				BabyId = baby.BabyId,
				Feedings = BabyMath.FeedCount(baby.Feedings),
				Golden = if baby.Golden == true then true else nil,
			})
		end
	end

	local equipped: { string } = {}
	for _, id in ipairs(if type(data.EquippedBabies) == "table" then data.EquippedBabies else {}) do
		if #equipped == slotCount(player) then
			break
		end
		if type(id) == "string" and ownedIds[id] and not table.find(equipped, id) then
			table.insert(equipped, id)
		end
	end

	data.Eggs = eggs
	data.Babies = owned
	data.EquippedBabies = equipped
	-- Old saves have no BabyOutfits (Reconcile adds {}); Clean also drops outfits of gone babies.
	data.BabyOutfits = BabyDress.Clean(data.BabyOutfits, owned, hatOwner(data))
	if type(data.GoldenEggs) ~= "number" or data.GoldenEggs < 0 or data.GoldenEggs % 1 ~= 0 then
		data.GoldenEggs = 0
	end
	player:SetAttribute("GoldenEggs", data.GoldenEggs)
	refreshHelpers(player, data)
	sync(player, data)
	checkMythic(player, data)
	task.defer(goldenAllowed, player)
end

local function dropEgg(player: Player, hatchSeconds: number): number?
	local data = PlayerData.Get(player)
	if not data or #data.Eggs >= Config.MaxPendingEggs then
		return nil
	end

	local rarity, babyId = BabyMath.RollEgg(rng)
	local now = os.time()
	table.insert(data.Eggs, {
		Id = HttpService:GenerateGUID(false),
		DropAt = now,
		HatchAt = now + hatchSeconds,
		Rarity = rarity,
		BabyId = babyId,
	})
	sync(player, data)
	player:SetAttribute("EggDroppedId", (player:GetAttribute("EggDroppedId") or 0) + 1)
	return #data.Eggs
end

function Babies.OnPop(player: Player, pops: number)
	if pops > 0 and pops % Config.EggEveryPops == 0 then
		dropEgg(player, Config.EggHatchSeconds)
	end
end

-- Awards a free nest egg (e.g. Daily Task Board bonus). Returns false if the nest is full.
function Babies.GrantFreeEgg(player: Player): boolean
	return dropEgg(player, Config.EggHatchSeconds) ~= nil
end

local function grantBaby(player: Player, data: PlayerData.Data, rarity: string, babyId: string)
	local instanceId = HttpService:GenerateGUID(false)
	table.insert(data.Babies, {
		InstanceId = instanceId,
		BabyId = babyId,
		Rarity = rarity,
	})
	-- Pets follow (#360): with nobody following yet, the new baby follows at once.
	if BabyMath.ShouldAutoEquip(#data.EquippedBabies, slotCount(player)) then
		table.insert(data.EquippedBabies, instanceId)
		refreshHelpers(player, data)
	end
	sync(player, data)
	player:SetAttribute("LastHatchedBabyId", babyId)
	player:SetAttribute("LastHatchedRarity", rarity)
	player:SetAttribute("LastHatchedEventId", (player:GetAttribute("LastHatchedEventId") or 0) + 1)
end

checkMythic = function(player, data)
	-- A Mythic reward can itself complete the collection goal.
	local due = MythicGoals.Due(data)
	while #due > 0 do
		for _, goal in due do
			data.MythicEarned[goal.BabyId] = true
			grantBaby(player, data, "Mythic", goal.BabyId)
		end
		due = MythicGoals.Due(data)
	end
	local stats = MythicGoals.Stats(data)
	for _, goal in Config.MythicGoals do
		player:SetAttribute("Mythic" .. goal.Stat, (stats :: any)[goal.Stat])
	end
end

function Babies.CheckMythic(player: Player, data: PlayerData.Data)
	checkMythic(player, data)
end

-- Grants a server-decided exclusive baby directly (e.g. 28-day daily login milestone).
function Babies.GrantExclusiveBaby(player: Player, babyId: string, rarityId: string): boolean
	local data = PlayerData.Get(player)
	local rarity = BabyMath.FindBaby(babyId)
	if not data or not rarity or rarity.Id ~= rarityId then
		return false
	end
	grantBaby(player, data, rarity.Id, babyId)
	checkMythic(player, data)
	return true
end

local function hatchEgg(player: Player, eggIndex: number)
	local data = PlayerData.Get(player)
	local egg = if data then data.Eggs[eggIndex] else nil
	if not data or not egg or os.time() < egg.HatchAt then
		return
	end

	table.remove(data.Eggs, eggIndex)
	grantBaby(player, data, egg.Rarity, egg.BabyId)
	checkMythic(player, data)
end

-- Golden Egg (issue #279): coins only, hatches at once with the same reveal as a nest egg.
local function buyGoldenEgg(player: Player): string
	local data = PlayerData.Get(player)
	if not data then
		return "error"
	end
	if not goldenAllowed(player) then
		return "policy"
	end
	if PlayerData.Get(player) ~= data then
		return "error"
	end
	-- The Golden Egg is laid in the nest and cracks right away, so the nest needs a free spot.
	if #data.Eggs >= Config.MaxPendingEggs then
		return "full"
	end
	local eggNumber = data.GoldenEggs + 1
	local rarity, babyId = BabyMath.RollGoldenEgg(rng, eggNumber)
	if not PlayerData.AddCash(player, -Config.GoldenEgg.Price) then
		return "coins"
	end
	if not pcall(grantBaby, player, data, rarity, babyId) then
		PlayerData.AddCash(player, Config.GoldenEgg.Price)
		return "error"
	end
	checkMythic(player, data)
	data.GoldenEggs = eggNumber
	player:SetAttribute("GoldenEggs", eggNumber)
	PlayerData.Save(player)
	return "ok"
end

function Babies.StudioHatchEgg(player: Player): boolean
	if not RunService:IsStudio() then
		return false
	end
	local eggIndex = dropEgg(player, 0)
	if not eggIndex then
		return false
	end
	hatchEgg(player, eggIndex)
	return true
end

function Babies.StudioDropEgg(player: Player, hatchSeconds: number?)
	if RunService:IsStudio() then
		local seconds = hatchSeconds or Config.EggHatchSeconds
		assert(seconds >= 0 and seconds % 1 == 0, "Expected a nonnegative integer hatch timer")
		dropEgg(player, seconds)
	end
end

function Babies.StudioFastForwardEggs(player: Player)
	if not RunService:IsStudio() then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local now = os.time()
	for _, egg in data.Eggs do
		egg.HatchAt = now
	end
	sync(player, data)
end

-- A completed walk-fed delivery levels the babies that helped.
function Babies.OnDelivery(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local changed = false
	for _, baby in data.Babies do
		if table.find(data.EquippedBabies, baby.InstanceId) then
			local feedings = BabyMath.FeedCount(BabyMath.FeedCount(baby.Feedings) + 1)
			if feedings ~= baby.Feedings then
				baby.Feedings = feedings
				changed = true
			end
		end
	end
	if changed then
		sync(player, data)
	end
end

function Babies.PopBonus(player: Player): number
	local bonus = 0
	local helpers = pendingHelpers[player] or activeHelpers[player]
	if helpers and PlayerData.Get(player) then
		for _, helper in helpers do
			bonus += helper.rarity.PopPayoutBonus
		end
	end
	return bonus
end

function Babies.Init(addMass: (Player, number) -> ())
	Players.PlayerRemoving:Connect(function(player)
		activeHelpers[player] = nil
		pendingHelpers[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		for player, helpers in pendingHelpers do
			activeHelpers[player] = if #helpers > 0 then helpers else nil
		end
		table.clear(pendingHelpers)
		local now = os.clock()
		for player, helpers in activeHelpers do
			local data = PlayerData.Get(player)
			local food = data and Config.Foods[data.FoodLevel]
			if not food then
				continue
			end
			for _, helper in helpers do
				local deadline = helper.deadline
				if not deadline then
					helper.deadline = now + helper.rarity.IntervalSeconds
				elseif now >= deadline then
					helper.deadline = now + helper.rarity.IntervalSeconds
					addMass(player, food.Mass * helper.rarity.MassShare)
					local remotes = ReplicatedStorage:FindFirstChild("Remotes")
					local event = remotes and remotes:FindFirstChild(RemoteNames.FoodThrown)
					if event and event:IsA("RemoteEvent") then
						event:FireAllClients(player, player, food.Id, helper.id)
					end
				end
			end
		end
	end)
	RemoteGuard.On(RemoteNames.EquipBaby, 2, function(id, slot, ...)
		return select("#", ...) == 0
			and typeof(id) == "string"
			and #id <= 64
			and typeof(slot) == "number"
			and slot % 1 == 0
			and slot >= 1
			and slot <= Config.BabyMaxFollowers
	end, function(player, id: string, slot: number)
		local data = PlayerData.Get(player)
		if not data or slot > slotCount(player) then
			return
		end
		if id == "" then
			if slot <= #data.EquippedBabies then
				table.remove(data.EquippedBabies, slot)
			end
		else
			local owned = false
			for _, baby in data.Babies do
				if baby.InstanceId == id then
					owned = true
					break
				end
			end
			if
				not owned
				or table.find(data.EquippedBabies, id)
				or slot > #data.EquippedBabies + 1
			then
				return
			end
			data.EquippedBabies[slot] = id
		end
		refreshHelpers(player, data)
		sync(player, data)
	end)

	RemoteGuard.On(RemoteNames.MergeBaby, 1, function(id, ...)
		return select("#", ...) == 0 and typeof(id) == "string" and #id <= 64
	end, function(player, id: string)
		local data = PlayerData.Get(player)
		local keeper = data and findOwned(data, id)
		if not data or not keeper then
			return
		end
		local donors = BabyMath.GoldenDonors(data.Babies, data.EquippedBabies, keeper)
		if #donors ~= Config.BabyPower.GoldenCopies - 1 then
			return
		end
		local consumed = {}
		local feedings = BabyMath.FeedCount(keeper.Feedings)
		for _, donor in donors do
			consumed[donor.InstanceId] = true
			data.BabyOutfits[donor.InstanceId] = nil
			feedings = math.max(feedings, BabyMath.FeedCount(donor.Feedings))
		end
		for i = #data.Babies, 1, -1 do
			if consumed[data.Babies[i].InstanceId] then
				table.remove(data.Babies, i)
			end
		end
		keeper.Feedings = feedings
		keeper.Golden = true
		sync(player, data)
	end)
	RemoteGuard.On(RemoteNames.DressBaby, 4, function(id, slot, value, ...)
		return select("#", ...) == 0
			and typeof(id) == "string"
			and #id <= 64
			and typeof(slot) == "string"
			and #slot <= 16
			and (
				typeof(value) == "string" and #value <= 32
				or typeof(value) == "number"
				or typeof(value) == "boolean"
			)
	end, function(player, id: string, slot: string, value: string | number | boolean)
		local data = PlayerData.Get(player)
		local baby = data and findOwned(data, id)
		if not data or not baby or not BabyDress.Allows(baby.Rarity, slot) then
			return
		end
		local empty = BabyDress.IsEmpty(value)
		if not empty and not BabyDress.ValidValue(slot, value, hatOwner(data)) then
			return
		end
		local outfit = table.clone(data.BabyOutfits[id] or {})
		outfit[slot] = if empty then nil else value
		local outfits = table.clone(data.BabyOutfits)
		outfits[id] = if next(outfit) then outfit else nil
		data.BabyOutfits = outfits
		syncJson(player, "BabyOutfitsJson", outfits)
	end)
	PlayerData.ProfileLoaded:Connect(load)
	for _, player in Players:GetPlayers() do
		load(player)
	end
	RemoteGuard.On(RemoteNames.HatchEgg, 1, function(eggIndex, ...)
		return select("#", ...) == 0
			and type(eggIndex) == "number"
			and eggIndex >= 1
			and eggIndex <= Config.MaxPendingEggs
			and eggIndex % 1 == 0
	end, hatchEgg)
	local goldenRemote = ReplicatedStorage.Remotes[RemoteNames.BuyGoldenEgg] :: RemoteEvent
	RemoteGuard.On(RemoteNames.BuyGoldenEgg, 1, function(...)
		return select("#", ...) == 0
	end, function(player)
		goldenRemote:FireClient(player, buyGoldenEgg(player))
	end)
end

return table.freeze(Babies)
