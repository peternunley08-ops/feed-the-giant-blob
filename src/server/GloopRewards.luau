--!strict
--[[
GloopRewards (issue #80): pays the Great Gloop's helpers when a round ends. Free, no Robux.

Who gets what (numbers in Config.GreatGloop, math in shared/GloopMath):
- No throws (AFK): nothing.
- POP, MinRewardHits+ throws: PopTokens Gloop Tokens and a free roll for a Prizes item
  (odds shown on the HUD). An item they already own becomes one extra Gloop Token instead.
- POP, MinHits+ throws: PopFloorSeconds of their own throwing income, plus up to
  PopShareSeconds more for feeding up to MaxShareRatio fair shares.
- A nap, or a POP with fewer than MinHits throws: NapSeconds of income times
  that player's share of the bar.
Coins go through Bonuses (Big Bang and Double Coins, like a Coin Bag) and PlayerData.AddCash.
Each player's client gets one GloopReward message for the card: (coins, tokens, prizeName).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local GloopMath = require(ReplicatedStorage.Shared.GloopMath)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Babies = require(script.Parent.Babies)
local BonusSources = require(script.Parent.BonusSources)
local GreatGloop = require(script.Parent.GreatGloop)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local Wardrobe = require(script.Parent.Wardrobe)

local settings = Config.GreatGloop
local GloopRewards = {}
local random = Random.new()
local initialized = false
local gloopReward =
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.GloopReward) :: RemoteEvent

local function payCoins(player: Player, seconds: number): number
	local data = PlayerData.Get(player)
	if not data or seconds <= 0 then
		return 0
	end
	local food = Config.Foods[data.FoodLevel]
	local cooldown = Config.ArmCooldowns[data.ArmLevel]
	if not food or not cooldown then
		return 0
	end
	local coinsPerThrow = math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier))
	local base = GloopMath.IncomeCoins(coinsPerThrow, cooldown, seconds)
	-- OwnsPass can yield, so check the player and their data again afterwards.
	local doublePass = PurchaseConfig.Passes.DoubleCoins
	local doubleCoins = doublePass ~= 0 and Purchases.OwnsPass(player, doublePass)
	if player.Parent ~= Players or PlayerData.Get(player) ~= data then
		return 0
	end
	-- The same progression and pass bonuses as a free Coin Bag.
	local coins = Bonuses.ApplyCoins(base, 1, BonusSources.DropCoins(data, doubleCoins))
	return if PlayerData.AddCash(player, coins) then coins else 0
end

-- Tokens and the prize roll for one POP helper. Returns (tokens, prize name or "").
local function payTokens(player: Player): (number, string)
	local data = PlayerData.Get(player)
	if not data then
		return 0, ""
	end
	local tokens = settings.PopTokens
	local prizeName = ""
	local prize = GloopMath.PrizeFor(random:NextNumber(0, 100))
	if prize then
		if data.Cosmetics[prize.Id] then
			tokens += 1
		elseif Wardrobe.Grant(player, prize.Id) then
			prizeName = prize.Name
		end
	end
	data.GloopTokens += tokens
	player:SetAttribute("GloopTokens", data.GloopTokens)
	return tokens, prizeName
end

local function payHelper(helper: GreatGloop.Helper, result: GreatGloop.Result, helpers: number)
	local player = helper.player
	local seconds =
		GloopMath.RewardSeconds(result.popped, helper.hits, helper.fill, result.goal, helpers)
	local earnsTokens = GloopMath.EarnsTokens(result.popped, helper.hits)
	if player.Parent ~= Players or (seconds <= 0 and not earnsTokens) then
		return
	end
	local data = PlayerData.Get(player)
	if data and result.popped and helper.hits >= settings.MinHits then
		data.GloopHelps += 1
		Babies.CheckMythic(player, data)
	end
	local tokens, prizeName = 0, ""
	if earnsTokens then
		tokens, prizeName = payTokens(player)
	end
	local coins = payCoins(player, seconds)
	if player.Parent == Players then
		gloopReward:FireClient(player, coins, tokens, prizeName)
	end
end

local function onFinished(result: GreatGloop.Result)
	local helpers = 0
	for _, helper in result.helpers do
		if helper.hits >= settings.MinHits then
			helpers += 1
		end
	end
	for _, helper in result.helpers do
		-- Each payout can yield (the pass check), so players are paid side by side.
		task.spawn(payHelper, helper, result, helpers)
	end
end

function GloopRewards.Init()
	if initialized then
		return
	end
	initialized = true
	GreatGloop.Finished:Connect(onFinished)
	local function sync(player: Player)
		local data = PlayerData.Get(player)
		if data then
			player:SetAttribute("GloopTokens", data.GloopTokens)
		end
	end
	PlayerData.CashChanged:Connect(sync)
	for _, player in Players:GetPlayers() do
		sync(player)
	end
end

return table.freeze(GloopRewards)
