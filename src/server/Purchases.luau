--!strict
-- Server-only purchases use the player's profile to remember recent receipts.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

assert(RunService:IsServer(), "Purchases must only be required on the server")

local PlayerData = require(script.Parent.PlayerData)
local MAX_PURCHASE_IDS = 50

type Grant = (player: Player) -> boolean
type ReceiptInfo = {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
}

local productGrants: { [number]: Grant } = {}
local processing: { [Player]: boolean } = {}
local passCache: { [Player]: { [number]: boolean } } = {}
local Purchases = {}

local function isValidId(id: number): boolean
	return id > 0 and id % 1 == 0
end

function Purchases.RegisterProduct(productId: number, grant: Grant)
	assert(isValidId(productId), "RegisterProduct requires a positive integer product ID")
	assert(productGrants[productId] == nil, "Product already registered")
	productGrants[productId] = grant
end

MarketplaceService.ProcessReceipt = function(receiptInfo: ReceiptInfo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local data = PlayerData.Get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(data.PurchaseIds, receiptInfo.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local grant = productGrants[receiptInfo.ProductId]
	if not grant or processing[player] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Serialize grants for a player, including callbacks that yield, so retries cannot overlap.
	processing[player] = true
	local success, granted = pcall(grant, player)
	processing[player] = nil
	if not success or granted ~= true or PlayerData.Get(player) ~= data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(data.PurchaseIds, receiptInfo.PurchaseId)
	while #data.PurchaseIds > MAX_PURCHASE_IDS do
		table.remove(data.PurchaseIds, 1)
	end

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Purchases.OwnsPass(player: Player, passId: number): boolean
	if not isValidId(passId) or player.Parent ~= Players then
		return false
	end

	local cache = passCache[player]
	if not cache then
		cache = {}
		passCache[player] = cache
	end
	local cached = cache[passId]
	if cached ~= nil then
		return cached
	end

	local success, ownsPass = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)
	if player.Parent ~= Players or passCache[player] ~= cache then
		return false
	end

	-- A successful purchase can update the cache while the ownership query yields.
	if cache[passId] ~= nil then
		return cache[passId] == true
	end
	if not success then
		return false -- Do not cache a service failure; the next call can retry.
	end

	cache[passId] = ownsPass == true
	return cache[passId] == true
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(
	function(player: Player, passId: number, wasPurchased: boolean)
		if player.Parent ~= Players then
			return
		end

		local cache = passCache[player]
		if not cache then
			cache = {}
			passCache[player] = cache
		end
		if wasPurchased then
			-- This server event confirms ownership even if an older query is still running.
			cache[passId] = true
		else
			cache[passId] = nil
		end
	end
)

Players.PlayerRemoving:Connect(function(player: Player)
	passCache[player] = nil
end)

return table.freeze(Purchases)
