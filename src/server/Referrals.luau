--!strict
-- Referral reward (M8): a player who joins through a friend's invite is rewarded once.
-- The server decides from Player:GetJoinData(); the client never asks for it.
-- The reward is saved in PlayerData, so rejoining never pays it again. Every id in
-- Config.Invites.ReferralRewardIds that is a Wardrobe item (the Buddy Cap) is granted through
-- Wardrobe.Grant; the Buddy Burger is still waiting for a later milestone.
-- Inviter thank-you (issue #150): coins when a referred friend gets their first POP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ReferralThanksMath = require(ReplicatedStorage.Shared.ReferralThanksMath)
local PlayerData = require(script.Parent.PlayerData)
local Wardrobe = require(script.Parent.Wardrobe)

local INVITER_THANKS_KIND = "InviterThanks"

local Referrals = {}

-- Studio can't fake invite join data, so in Studio a server-side attribute stands in for it:
--   game.Players.Player1:SetAttribute("StudioFakeReferrerId", 12345)
local STUDIO_FAKE_ATTRIBUTE = "StudioFakeReferrerId"

local checked: { [Player]: boolean } = {}
local toastIds: { [Player]: number } = {}

-- Gives the Wardrobe items of the referral reward. Safe to repeat: owned items stay owned.
local function grantItems(player: Player)
	for _, id in Config.Invites.ReferralRewardIds do
		if Wardrobe.IsItem(id) then
			Wardrobe.Grant(player, id)
		end
	end
end

local function displayName(player: Player): string
	return if player.DisplayName == "" then player.Name else player.DisplayName
end

local function referrerFrom(player: Player, joinData: { [string]: any }): number?
	local referrer = joinData.ReferredByPlayerId
	if
		typeof(referrer) ~= "number"
		or referrer <= 0
		or referrer % 1 ~= 0
		or referrer == player.UserId
	then
		return nil
	end
	return referrer
end

local function capState(data: PlayerData.Data): ReferralThanksMath.CapState
	return { Day = data.InviterThanksDay, Count = data.InviterThanksToday }
end

local function writeCapState(data: PlayerData.Data, state: ReferralThanksMath.CapState)
	data.InviterThanksDay = state.Day
	data.InviterThanksToday = state.Count
end

local function showThanksToast(inviter: Player, friendName: string, coins: number)
	local id = (toastIds[inviter] or 0) + 1
	toastIds[inviter] = id
	inviter:SetAttribute(
		"InviterThanksToast",
		`Your friend {friendName} got their first POP! +{coins}`
	)
	inviter:SetAttribute("InviterThanksToastId", id)
end

local function grantInviterCoins(
	inviter: Player,
	inviterData: PlayerData.Data,
	friendName: string,
	coins: number
): boolean
	local now = os.time()
	local ok, nextState = ReferralThanksMath.TryConsumeDailyGrant(
		capState(inviterData),
		Config.Referrals.InviterThanksPerDay,
		now
	)
	if not ok then
		return false
	end
	if not PlayerData.AddCash(inviter, coins) then
		return false
	end
	writeCapState(inviterData, nextState)
	showThanksToast(inviter, friendName, coins)
	return true
end

local function deliverInviterThanks(referrerId: number, friendName: string, coins: number)
	local inviter = Players:GetPlayerByUserId(referrerId)
	local inviterData = if inviter then PlayerData.Get(inviter) else nil
	if inviter and inviterData then
		grantInviterCoins(inviter, inviterData, friendName, coins)
		return
	end
	PlayerData.SendProfileMessage(referrerId, {
		Kind = INVITER_THANKS_KIND,
		FriendName = friendName,
		Coins = coins,
	})
end

function Referrals.OnJoinerFirstPop(joiner: Player, popsBefore: number)
	local data = PlayerData.Get(joiner)
	if
		not data
		or not ReferralThanksMath.ShouldRewardFirstPop(
			popsBefore,
			data.ReferredByUserId,
			data.InviterThanksTriggered
		)
	then
		return
	end
	data.InviterThanksTriggered = true
	local referrerId = data.ReferredByUserId
	if referrerId == joiner.UserId then
		return
	end
	deliverInviterThanks(referrerId, displayName(joiner), Config.Referrals.InviterThanksCoins)
end

local function onProfileMessage(
	player: Player,
	data: PlayerData.Data,
	message: { [string]: any },
	processed: () -> ()
)
	if message.Kind ~= INVITER_THANKS_KIND then
		return
	end
	local friendName = message.FriendName
	local coins = message.Coins
	if
		typeof(friendName) ~= "string"
		or friendName == ""
		or typeof(coins) ~= "number"
		or coins <= 0
	then
		processed()
		return
	end
	grantInviterCoins(player, data, friendName, math.floor(coins))
	processed()
end

PlayerData.RegisterProfileMessageHandler(onProfileMessage)

-- Grants the referral reward if this join came from an invite. True only the first time.
function Referrals.TryGrant(player: Player, joinData: { [string]: any }): boolean
	local data = PlayerData.Get(player)
	local referrer = referrerFrom(player, joinData)
	if not data or not referrer or data.ReferralRewarded then
		return false
	end
	data.ReferralRewarded = true
	data.ReferredByUserId = referrer
	for _, id in Config.Invites.ReferralRewardIds do
		data.Cosmetics[id] = true
	end
	player:SetAttribute("ReferralRewards", table.concat(Config.Invites.ReferralRewardIds, ","))
	player:SetAttribute("ReferralRewarded", true)
	grantItems(player)
	-- Only set on the grant itself, so the client thanks the player once (not on every rejoin).
	player:SetAttribute("ReferralJustGranted", os.time())
	print(
		`Referrals: {player.Name} joined from {referrer}'s invite and was granted`,
		table.concat(Config.Invites.ReferralRewardIds, ", ")
	)
	return true
end

local function onDataReady(player: Player)
	local data = PlayerData.Get(player)
	if checked[player] or not data then
		return
	end
	checked[player] = true
	player:SetAttribute("ReferralRewarded", data.ReferralRewarded)
	-- Players rewarded before the Buddy Cap existed get it now, once.
	if data.ReferralRewarded then
		grantItems(player)
		player:SetAttribute("ReferralRewards", table.concat(Config.Invites.ReferralRewardIds, ","))
	end

	local ok, joinData = pcall(player.GetJoinData, player)
	if ok and typeof(joinData) == "table" then
		Referrals.TryGrant(player, joinData)
	end

	if RunService:IsStudio() then
		player:GetAttributeChangedSignal(STUDIO_FAKE_ATTRIBUTE):Connect(function()
			local fakeId = player:GetAttribute(STUDIO_FAKE_ATTRIBUTE)
			local granted = Referrals.TryGrant(player, { ReferredByPlayerId = fakeId })
			print(`Referrals (Studio test): fake referrer {fakeId}, granted = {granted}`)
		end)
	end
end

function Referrals.Init()
	-- PlayerData fires CashChanged once the profile is ready, including on join.
	PlayerData.CashChanged:Connect(onDataReady)
	for _, player in Players:GetPlayers() do
		onDataReady(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checked[player] = nil
		toastIds[player] = nil
	end)
end

return table.freeze(Referrals)
