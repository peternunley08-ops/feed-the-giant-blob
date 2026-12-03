--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local Weather = require(script.Parent.Weather)

local Shop = {}

local function syncSnackStorm(player: Player)
	local data = PlayerData.Get(player)
	if data then
		player:SetAttribute("SnackStormEndsAt", data.SnackStormEndsAt)
	end
end

function Shop.Init()
	local products = PurchaseConfig.Products
	if products.SnackStorm ~= 0 then
		Purchases.RegisterProduct(products.SnackStorm, function(player: Player): boolean
			local data = PlayerData.Get(player)
			if not data then
				return false
			end
			data.SnackStormEndsAt = math.max(workspace:GetServerTimeNow(), data.SnackStormEndsAt)
				+ Config.SnackStormSeconds
			syncSnackStorm(player)
			return true
		end)
	end
	if products.CoinPile ~= 0 then
		Purchases.RegisterProduct(products.CoinPile, function(player: Player): boolean
			local data = PlayerData.Get(player)
			if not data then
				return false
			end
			local amount = BlobMath.CoinPileAmount(data.Tier, data.FoodLevel, data.ArmLevel)
			return PlayerData.AddCash(player, amount)
		end)
	end

	for _, pack in Config.CoinPacks do
		local id = (PurchaseConfig.CoinPacks :: any)[pack.Key] :: number
		if id ~= 0 then
			Purchases.RegisterProduct(id, function(player: Player): boolean
				local data = PlayerData.Get(player)
				if not data then
					return false -- not loaded yet: Roblox retries the receipt later
				end
				local amount =
					BlobMath.CoinPileAmount(data.Tier, data.FoodLevel, data.ArmLevel, pack.Seconds)
				return PlayerData.AddCash(player, amount)
			end)
		end
	end

	if products.PartyPopper > 0 then
		Purchases.RegisterProduct(products.PartyPopper, Weather.TriggerPartyPopper)
	end

	-- CashChanged also fires when a profile finishes loading.
	PlayerData.CashChanged:Connect(syncSnackStorm)
	for _, player in Players:GetPlayers() do
		syncSnackStorm(player)
	end
end

return table.freeze(Shop)
