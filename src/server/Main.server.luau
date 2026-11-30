--!strict
-- Server entry point. The server is the only place money, items, and stats change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local PlayerData = require(script.Parent.PlayerData)
require(script.Parent.Referrals) -- ProfileStore message handler before profiles finish loading.
local BigBang = require(script.Parent.BigBang)
local Blobs = require(script.Parent.Blobs)
local Weather = require(script.Parent.Weather)
local Feeding = require(script.Parent.Feeding)
local Nibblet = require(script.Parent.Nibblet)
local Shop = require(script.Parent.Shop)
local Babies = require(script.Parent.Babies)
local Rewards = require(script.Parent.Rewards)
local LiveOps = require(script.Parent.LiveOps)
local SnackStand = require(script.Parent.SnackStand)

-- Initialize receipt handling without registering placeholder products.
require(script.Parent.Purchases)
-- Create contract remotes; feature modules will register validated, rate-limited handlers.
local RemoteGuard = require(script.Parent.RemoteGuard)

RemoteGuard.On(RemoteNames.TutorialDone, 1, function(...)
	return select("#", ...) == 0
end, function(player)
	local data = PlayerData.Get(player)
	if data then
		data.TutorialDone = true
		player:SetAttribute("TutorialDone", true)
	end
end)

local function updateLeaderstats(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	player:SetAttribute("TutorialDone", data.TutorialDone)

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

PlayerData.CashChanged:Connect(updateLeaderstats)
for _, player in Players:GetPlayers() do
	updateLeaderstats(player)
end

BlobMath.Init()
require(script.Parent.Friends).Init()
Blobs.Init()
require(script.Parent.OfflineFill).Init()
Weather.Init()
BigBang.Init()
Feeding.Init()
Nibblet.Init()
Shop.Init()
Babies.Init(Blobs.AddMass)
Rewards.Init()
require(script.Parent.Referrals).Init()
LiveOps.Init()
require(script.Parent.VillageTree).Init()
require(script.Parent.Shouts).Init()
SnackStand.Init()
-- After SnackStand, Weather and LiveOps: publishes each player's BoostsJson for the HUD.
require(script.Parent.BonusSources).Init()
require(script.Parent.VillageStalls).Init()
require(script.Parent.Wardrobe).Init()
require(script.Parent.RedeemCodes).Init()
require(script.Parent.Advent).Init()
-- Surprise drops (issue #78): free gifts that fall on your plot while the bar fills.
require(script.Parent.Drops).Init()
-- The Great Gloop (issue #80): after LiveOps (admin list); Feeding sends it throws.
require(script.Parent.GreatGloop).Init()
require(script.Parent.GloopRewards).Init()
require(script.Parent.SquishPark).Init()

if RunService:IsStudio() then
	require(script.Parent.StudioTestHooks).Init()
end

if workspace:FindFirstChild("Map") then
	warn("Feed the Giant Blob server started.")
else
	warn(
		"Feed the Giant Blob: Workspace.Map is missing. Disconnect Rojo, connect to localhost:34874, and sync."
	)
end
