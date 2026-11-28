--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BabyMath = require(ReplicatedStorage.Shared.BabyMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

export type EggEntry = PlayerData.EggEntry
export type BabyEntry = PlayerData.BabyEntry

local Babies = {}
local rng = Random.new()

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
			table.insert(
				owned,
				{ InstanceId = baby.InstanceId, Rarity = baby.Rarity, BabyId = baby.BabyId }
			)
		end
	end

	local equipped: { string } = {}
	for _, id in ipairs(if type(data.EquippedBabies) == "table" then data.EquippedBabies else {}) do
		if #equipped == Config.BabySlots then
			break
		end
		if type(id) == "string" and ownedIds[id] and not table.find(equipped, id) then
			table.insert(equipped, id)
		end
	end

	data.Eggs = eggs
	data.Babies = owned
	data.EquippedBabies = equipped
	sync(player, data)
end

local function dropEgg(player: Player, hatchSeconds: number)
	local data = PlayerData.Get(player)
	if not data or #data.Eggs >= Config.MaxPendingEggs then
		return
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
end

function Babies.OnPop(player: Player, pops: number)
	if pops > 0 and pops % Config.EggEveryPops == 0 then
		dropEgg(player, Config.EggHatchSeconds)
	end
end

local function hatchEgg(player: Player, eggIndex: number)
	local data = PlayerData.Get(player)
	local egg = if data then data.Eggs[eggIndex] else nil
	if not data or not egg or os.time() < egg.HatchAt then
		return
	end

	table.remove(data.Eggs, eggIndex)
	table.insert(data.Babies, {
		InstanceId = HttpService:GenerateGUID(false),
		BabyId = egg.BabyId,
		Rarity = egg.Rarity,
	})
	sync(player, data)
	player:SetAttribute("LastHatchedBabyId", egg.BabyId)
	player:SetAttribute("LastHatchedRarity", egg.Rarity)
	player:SetAttribute("LastHatchedEventId", (player:GetAttribute("LastHatchedEventId") or 0) + 1)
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

function Babies.Init()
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
end

return table.freeze(Babies)
