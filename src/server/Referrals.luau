--!strict
-- Referral reward (M8): a player who joins through a friend's invite is rewarded once.
-- The server decides from Player:GetJoinData(); the client never asks for it.
-- The reward is saved in PlayerData, so rejoining never pays it again. Every id in
-- Config.Invites.ReferralRewardIds that is a Wardrobe item (the Buddy Cap) is granted through
-- Wardrobe.Grant.
-- Inviter thank-you (issue #150): coins when a referred friend gets their first POP.
-- Buddy Burger (idea #9): the inviter gets one Snack Bag snack, once, after
-- Config.Referrals.BuddyBurgerMilestone rewarded joins. Counted apart from the thank-you above.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ReferralThanksMath = require(ReplicatedStorage.Shared.ReferralThanksMath)
local PlayerData = require(script.Parent.PlayerData)
local SnackStand = require(script.Parent.SnackStand)
local Wardrobe = require(script.Parent.Wardrobe)

local Referrals = {}

local INVITER_LOAD_WAIT_SECONDS = 10

-- Studio can't fake invite join data, so in Studio a server-side attribute stands in for it:
--   game.Players.Player1:SetAttribute("StudioFakeReferrerId", 12345)
local STUDIO_FAKE_ATTRIBUTE = "StudioFakeReferrerId"
local JOIN_MESSAGE_TYPE = "ReferralJoin"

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

-- Shows a banner through the InviterThanksFx client (also used by the baby gift).
function Referrals.ShowToast(inviter: Player, text: string)
	local id = (toastIds[inviter] or 0) + 1
	toastIds[inviter] = id
	inviter:SetAttribute("InviterThanksToast", text)
	inviter:SetAttribute("InviterThanksToastId", id)
end

-- The flag only flips on a real grant, so a full Snack Bag just waits for the inviter's next join.
local function tryGrantBuddyBurger(inviter: Player, data: PlayerData.Data)
	local burger = Config.Referrals.BuddyBurger
	if
		not ReferralThanksMath.ShouldGrantBuddyBurger(
			data.ReferralJoins,
			Config.Referrals.BuddyBurgerMilestone,
			data.BuddyBurgerGiven
		) or not SnackStand.GiveSnack(inviter, burger.Id)
	then
		return
	end
	data.BuddyBurgerGiven = true
	Referrals.ShowToast(inviter, `Your friends joined! You got a {burger.Name}!`)
end

local function countJoin(inviter: Player)
	local data = PlayerData.Get(inviter)
	if data then
		data.ReferralJoins += 1
		tryGrantBuddyBurger(inviter, data)
	end
end

-- Counts one rewarded join for the inviter: now if their profile is loaded here, otherwise as a
-- saved message that lands on their next join. Runs in its own thread (the message call yields).
-- shortcut: the joiner flag and the inviter count save apart; a crash between can drop one count.
local function creditInviter(inviterId: number)
	local inviter = Players:GetPlayerByUserId(inviterId)
	if inviter and PlayerData.Get(inviter) then
		countJoin(inviter)
	elseif not RunService:IsStudio() then -- Studio's fake referrer ids have no profile to message.
		PlayerData.SendMessage(inviterId, { Type = JOIN_MESSAGE_TYPE })
	end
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
	Referrals.ShowToast(inviter, `Your friend {friendName} got their first POP! +{coins}`)
	return true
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
	local referrerId = data.ReferredByUserId
	if referrerId == joiner.UserId then
		return
	end
	local inviter = Players:GetPlayerByUserId(referrerId)
	if not inviter then
		return
	end
	-- The inviter may still be loading their profile; give it a short grace window (runs in a spawned thread).
	local inviterData = PlayerData.Get(inviter)
	local waited = 0
	while not inviterData and inviter.Parent and waited < INVITER_LOAD_WAIT_SECONDS do
		waited += task.wait(0.5)
		inviterData = PlayerData.Get(inviter)
	end
	-- Re-read the joiner after yielding: they may have left, or a second POP may have already granted.
	data = PlayerData.Get(joiner)
	if not inviterData or not data or data.InviterThanksTriggered then
		return
	end
	local friendName = displayName(joiner)
	local coins = Config.Referrals.InviterThanksCoins
	if not grantInviterCoins(inviter, inviterData, friendName, coins) then
		return
	end
	-- shortcut: joiner flag and inviter coins save in separate profiles; a crash between saves can drop or repeat one 250-coin gift, upgrade to a gift id if gifts grow.
	data.InviterThanksTriggered = true
end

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
	task.spawn(creditInviter, referrer)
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
	tryGrantBuddyBurger(player, data) -- an earlier full bag, or a count that arrived while away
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
	PlayerData.MessageReceived:Connect(function(player, message)
		if typeof(message) == "table" and message.Type == JOIN_MESSAGE_TYPE then
			countJoin(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		onDataReady(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checked[player] = nil
		toastIds[player] = nil
	end)
end

return table.freeze(Referrals)
