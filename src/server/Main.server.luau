--!strict
-- Server entry point. The server is the only place money, items, and stats change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local Badges = require(script.Parent.Badges)

-- Initialize receipt handling without registering placeholder products.
require(script.Parent.Purchases)
-- Create contract remotes; feature modules will register validated, rate-limited handlers.
require(script.Parent.RemoteGuard)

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

PlayerData.CashChanged:Connect(updateLeaderstats)
for _, player in Players:GetPlayers() do
	updateLeaderstats(player)
end

BlobMath.Init()
require(script.Parent.Friends).Init()
-- Starter blob picker (issue #300): before Blobs/OfflineFill so first-join LastOnline == 0 is intact.
require(script.Parent.StarterBlob).Init()
Blobs.Init()
require(script.Parent.BlobMoods).Init()
require(script.Parent.OfflineFill).Init()
Weather.Init()
BigBang.Init()
Feeding.Init()
Nibblet.Init()
Shop.Init()
Babies.Init(Blobs.AddMass)
require(script.Parent.SnackPiles).Init()
-- Walk-Fed Leash Blobs (issue #245): server-measured walking charges a burst for your own blob.
require(script.Parent.LeashFeed).Init()
Rewards.Init()
Badges.Init()
require(script.Parent.Referrals).Init()
LiveOps.Init()
require(script.Parent.MegaPopHour).Init()
require(script.Parent.VillageTree).Init()
require(script.Parent.Shouts).Init()
SnackStand.Init()
-- After SnackStand, Weather and LiveOps: publishes each player's BoostsJson for the HUD.
require(script.Parent.BonusSources).Init()
require(script.Parent.VillageStalls).Init()
require(script.Parent.HomeAreas).Init()
require(script.Parent.Wardrobe).Init()
require(script.Parent.WeeklyLimited).Init()
require(script.Parent.RedeemCodes).Init()
require(script.Parent.Advent).Init()
-- Surprise drops (issue #78): free gifts that fall on your plot while the bar fills.
require(script.Parent.Drops).Init()
-- The Great Gloop (issue #80): after LiveOps (admin list); Feeding sends it throws.
require(script.Parent.GreatGloop).Init()
require(script.Parent.GloopRewards).Init()
require(script.Parent.SquishPark).Init()
require(script.Parent.SkyLap).Init()
require(script.Parent.BabyGift).Init()
-- Wish lantern dock (issue #216): Christmas only; checks the picked color, distance and cooldown.
require(script.Parent.WishLanterns).Init()
-- Snowball piles (issue #222): Christmas only; harmless throwing, validated and capped.
require(script.Parent.Snowballs).Init()
-- Village seats (issue #224): Christmas only; invisible Seats at the stools and sofas the client draws.
require(script.Parent.VillageSeats).Init()
-- Hillside lodge (issue #236, all year since #321): lodge seats and server-shared sticker guestbook.
require(script.Parent.LodgeGuestbook).Init()
-- Village treats (issue #230): Christmas only; cosmetic Tools from the shop counters.
require(script.Parent.Treats).Init()
-- Settings panel (issue #275): saved music and sound volumes and Reduced Motion.
require(script.Parent.Settings).Init()
-- Worlds (issues #301, #321): sequential coin gates, open all year.
require(script.Parent.Worlds).Init()
-- Daily Task Board (issue #298): 3 daily tasks + free egg bonus, server-tracked.
require(script.Parent.TaskBoard).Init()
-- Blob Pass (issue #302): free + premium season track with server-only XP and claims.
require(script.Parent.BlobPass).Init()
-- Plaza bell (issue #335): free cosmetic sparkle, reach + cooldown checked here.
require(script.Parent.MapBell).Init()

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
