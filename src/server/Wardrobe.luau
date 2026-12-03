--!strict
-- Blob Wardrobe (M23): preset blob names, hats and plot themes.
-- Clients send only list indexes and item ids. The server checks every value and ownership,
-- saves to PlayerData, and publishes what is worn as player attributes:
--   BlobName (string, "" = none), Hat (item id, "" = none), Theme (item id).
-- No free text is ever accepted from a client.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Wardrobe = {}

type Item = { Id: string, Name: string, Free: boolean?, Robux: string? }

local SLOTS: { [string]: { Item } } = {
	Hat = Config.Wardrobe.Hats :: any,
	Theme = Config.Wardrobe.Themes :: any,
}

local published: { [Player]: boolean } = {}

local function findItem(slot: string, id: string): Item?
	local items = SLOTS[slot]
	if not items then
		return nil
	end
	for _, item in items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

local function owns(data: PlayerData.Data, item: Item): boolean
	return item.Free == true or data.Cosmetics[item.Id] == true
end

local function nameFrom(prefix: number, suffix: number): string
	local first = Config.NamePrefixes[prefix]
	local second = Config.NameSuffixes[suffix]
	return if first and second then first .. " " .. second else ""
end

local function publish(player: Player, data: PlayerData.Data)
	local equipped = data.Equipped
	-- Drop anything no longer valid (an item removed from Config, or ownership lost).
	local hat = findItem("Hat", equipped.Hat)
	if equipped.Hat ~= "" and not (hat and owns(data, hat)) then
		equipped.Hat = ""
	end
	local theme = findItem("Theme", equipped.Theme)
	if not (theme and owns(data, theme)) then
		equipped.Theme = "Classic"
	end
	player:SetAttribute("BlobName", nameFrom(equipped.NamePrefix, equipped.NameSuffix))
	player:SetAttribute("Hat", equipped.Hat)
	player:SetAttribute("Theme", equipped.Theme)
	-- Owned non-free items, comma-separated, so the client can show locks without asking.
	local ownedIds = {}
	for id, owned in data.Cosmetics do
		if owned then
			table.insert(ownedIds, id)
		end
	end
	table.sort(ownedIds)
	player:SetAttribute("Cosmetics", table.concat(ownedIds, ","))
end

local function wholeIn(value: any, count: number): boolean
	return typeof(value) == "number" and value % 1 == 0 and value >= 1 and value <= count
end

-- Gives a player a cosmetic for good (for streaks, referrals, Dex rewards, events or a
-- purchase). Saved in PlayerData.Cosmetics, so it survives a rejoin. Granting an owned item
-- again changes nothing. False for an id that isn't a Wardrobe item.
function Wardrobe.IsItem(id: string): boolean
	return findItem("Hat", id) ~= nil or findItem("Theme", id) ~= nil
end

function Wardrobe.Grant(player: Player, id: string): boolean
	local data = PlayerData.Get(player)
	if not data or not Wardrobe.IsItem(id) then
		return false
	end
	data.Cosmetics[id] = true
	publish(player, data)
	return true
end

-- Robux themes are game passes (PurchaseConfig.Themes); id 0 keeps one off sale.
local function themePass(item: Item): number
	return if item.Robux then (PurchaseConfig.Themes :: any)[item.Robux] or 0 else 0
end

-- Owning the pass is the source of truth, so a pass bought anywhere unlocks its theme on join.
local function grantOwnedThemes(player: Player)
	for _, item in SLOTS.Theme do
		local passId = themePass(item)
		-- A failed ownership query is not cached, so a couple of retries cover a Roblox hiccup.
		for attempt = 1, 3 do
			if passId == 0 or player.Parent == nil then
				break
			end
			if Purchases.OwnsPass(player, passId) then
				Wardrobe.Grant(player, item.Id)
				break
			end
			if attempt < 3 then
				task.wait(5)
			end
		end
	end
end

function Wardrobe.Init()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			if not wasPurchased then
				return
			end
			for _, item in SLOTS.Theme do
				if passId ~= 0 and themePass(item) == passId then
					Wardrobe.Grant(player, item.Id)
				end
			end
		end
	)

	RemoteGuard.On(RemoteNames.SetName, 1, function(...)
		if select("#", ...) ~= 2 then
			return false
		end
		local prefix, suffix = ...
		return wholeIn(prefix, #Config.NamePrefixes) and wholeIn(suffix, #Config.NameSuffixes)
	end, function(player, prefix: number, suffix: number)
		local data = PlayerData.Get(player)
		if data then
			data.Equipped.NamePrefix = prefix
			data.Equipped.NameSuffix = suffix
			publish(player, data)
		end
	end)

	RemoteGuard.On(RemoteNames.EquipCosmetic, 2, function(...)
		if select("#", ...) ~= 2 then
			return false
		end
		local slot, id = ...
		return typeof(slot) == "string"
			and SLOTS[slot] ~= nil
			and typeof(id) == "string"
			and #id <= 32
	end, function(player, slot: string, id: string)
		local data = PlayerData.Get(player)
		if not data then
			return
		end
		if slot == "Hat" and id == "" then
			data.Equipped.Hat = ""
			publish(player, data)
			return
		end
		local item = findItem(slot, id)
		if not item or not owns(data, item) then
			return
		end
		if slot == "Hat" then
			data.Equipped.Hat = id
		else
			data.Equipped.Theme = id
		end
		publish(player, data)
	end)

	-- PlayerData fires CashChanged once a profile is ready, including on join.
	local function onReady(player: Player)
		local data = PlayerData.Get(player)
		if data and not published[player] then
			published[player] = true
			publish(player, data)
			task.spawn(grantOwnedThemes, player)
		end
	end
	PlayerData.CashChanged:Connect(onReady)
	for _, player in Players:GetPlayers() do
		onReady(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		published[player] = nil
	end)
end

return table.freeze(Wardrobe)
