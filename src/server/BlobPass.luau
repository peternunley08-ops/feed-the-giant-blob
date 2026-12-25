--!strict
-- Blob Pass server service (issue #302): server-only XP, game-pass checks, rate-limited claims
-- and ProfileStore persistence. Never trusts the client for XP, ownership or reward grants.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlobPassMath = require(ReplicatedStorage.Shared.BlobPassMath)
local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local PrivateState = require(script.Parent.PrivateState)
local Purchases = require(script.Parent.Purchases)
local RemoteGuard = require(script.Parent.RemoteGuard)
local SnackStand = require(script.Parent.SnackStand)
local Wardrobe = require(script.Parent.Wardrobe)

local PASS = Config.BlobPass
local PREMIUM_ID = PurchaseConfig.Passes.BlobPassPremium
local claiming: { [Player]: boolean } = {}
local BlobPass = {}

local function ensureState(data: PlayerData.Data): BlobPassMath.PassState
	local clean = BlobPassMath.Sanitize(data.BlobPass)
	data.BlobPass = clean
	return clean
end

local function publish(player: Player, ownsPremium: boolean?)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local state = ensureState(data)
	PrivateState.Set(player, "BlobPassXp", state.Xp) -- changes on every throw
	player:SetAttribute("BlobPassFreeMask", state.FreeMask)
	player:SetAttribute("BlobPassPremiumMask", state.PremiumMask)
	if ownsPremium ~= nil then
		player:SetAttribute("BlobPassPremiumOwned", ownsPremium)
	elseif player:GetAttribute("BlobPassPremiumOwned") == nil then
		player:SetAttribute("BlobPassPremiumOwned", false)
	end
end

local function refreshPremium(player: Player)
	if PREMIUM_ID <= 0 then
		publish(player, false)
		return
	end
	task.spawn(function()
		local owns = Purchases.OwnsPass(player, PREMIUM_ID)
		if player.Parent == Players then
			publish(player, owns)
		end
	end)
end

local function addXp(player: Player, amount: number)
	if amount <= 0 or not BlobPassMath.IsActive(os.time()) then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local state = ensureState(data)
	local nextXp = BlobPassMath.SanitizeXp(state.Xp + amount)
	if nextXp ~= state.Xp then
		state.Xp = nextXp
		publish(player, nil)
	end
end

function BlobPass.OnThrow(player: Player)
	addXp(player, PASS.XpPerThrow)
end

function BlobPass.OnPop(player: Player)
	addXp(player, PASS.XpPerPop)
end

local function grantReward(
	player: Player,
	data: PlayerData.Data,
	reward: BlobPassMath.Reward
): (boolean, string)
	if reward.Kind == "Coins" then
		local ok = reward.Amount ~= nil and PlayerData.AddCash(player, reward.Amount)
		return ok, if ok then "ok" else "error"
	elseif reward.Kind == "Snack" then
		if not reward.Id or not SnackStand.GiveSnack(player, reward.Id) then
			return false, "bag_full"
		end
		return true, "ok"
	elseif reward.Kind == "Cosmetic" then
		if not reward.Id then
			return false, "error"
		end
		if data.Cosmetics[reward.Id] == true then
			local fallback = reward.FallbackCoins or 0
			if fallback > 0 and not PlayerData.AddCash(player, fallback) then
				return false, "error"
			end
			return true, "ok"
		end
		local granted = Wardrobe.Grant(player, reward.Id)
		return granted, if granted then "ok" else "error"
	end
	return false, "error"
end

function BlobPass.Init()
	local remote =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.ClaimBlobPass) :: RemoteEvent

	RemoteGuard.On(
		RemoteNames.ClaimBlobPass,
		PASS.ClaimRateLimit,
		function(tier: any, track: any, ...: any)
			return select("#", ...) == 0
				and typeof(tier) == "number"
				and tier % 1 == 0
				and tier >= 1
				and tier <= BlobPassMath.TierCount()
				and (track == "Free" or track == "Premium")
		end,
		function(player: Player, tier: number, track: BlobPassMath.Track)
			if claiming[player] then
				return
			end
			claiming[player] = true
			local ownsPremium = false
			if track == "Premium" then
				ownsPremium = PREMIUM_ID > 0 and Purchases.OwnsPass(player, PREMIUM_ID)
				if player.Parent == Players then
					player:SetAttribute("BlobPassPremiumOwned", ownsPremium)
				end
			end

			local data = PlayerData.Get(player)
			if not data or player.Parent ~= Players then
				claiming[player] = nil
				return
			end
			local state = ensureState(data)
			local can, reason = BlobPassMath.CanClaim(state, tier, track, ownsPremium)
			local reward = if can then BlobPassMath.RewardFor(tier, track) else nil
			if not can or not reward then
				claiming[player] = nil
				remote:FireClient(player, reason, tier, track)
				return
			end

			local granted, status = grantReward(player, data, reward)
			if not granted then
				claiming[player] = nil
				remote:FireClient(player, status, tier, track)
				return
			end

			if track == "Free" then
				state.FreeMask = BlobPassMath.MarkClaimed(state.FreeMask, tier)
			else
				state.PremiumMask = BlobPassMath.MarkClaimed(state.PremiumMask, tier)
			end
			PlayerData.Save(player)
			publish(player, nil)
			claiming[player] = nil
			remote:FireClient(player, "ok", tier, track)
		end
	)

	PlayerData.ProfileLoaded:Connect(function(player: Player)
		publish(player, false)
		refreshPremium(player)
	end)
	for _, player in Players:GetPlayers() do
		publish(player, false)
		refreshPremium(player)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, purchased: boolean)
			if
				PREMIUM_ID > 0
				and passId == PREMIUM_ID
				and purchased
				and player.Parent == Players
			then
				publish(player, true)
			end
		end
	)
	Players.PlayerRemoving:Connect(function(player: Player)
		claiming[player] = nil
	end)
end

return table.freeze(BlobPass)
