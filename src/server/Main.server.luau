--!strict
-- Server entry point. The server is the only place money, items, and stats change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local RemoteGuard = require(script.Parent.RemoteGuard)

local EXAMPLE_PRODUCT_CASH = 100

if PurchaseConfig.Products.ExampleProduct ~= 0 then
	Purchases.RegisterProduct(
		PurchaseConfig.Products.ExampleProduct,
		function(player: Player): boolean
			return PlayerData.AddCash(player, EXAMPLE_PRODUCT_CASH)
		end
	)
end

RemoteGuard.On(RemoteNames.Ping, 2, function(...: any): boolean
	return select("#", ...) == 0
end, function(_player: Player) end)

local function updateLeaderstats(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local cash = leaderstats:FindFirstChild("Cash")
	if not cash then
		cash = Instance.new("IntValue")
		cash.Name = "Cash"
		cash.Parent = leaderstats
	end
	if cash:IsA("IntValue") then
		cash.Value = data.Cash
	end
end

local function payEveryone()
	for _, player in Players:GetPlayers() do
		PlayerData.AddCash(player, Config.CashPerTick)
	end
end

PlayerData.CashChanged:Connect(updateLeaderstats)
for _, player in Players:GetPlayers() do
	updateLeaderstats(player)
end

-- Starter income loop so a fresh game shows something working on the leaderboard.
task.spawn(function()
	while true do
		task.wait(Config.TickSeconds)
		payEveryone()
	end
end)
