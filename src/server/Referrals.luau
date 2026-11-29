--!strict
-- Referral reward (M8): a player who joins through a friend's invite is rewarded once.
-- The server decides from Player:GetJoinData(); the client never asks for it.
-- The reward is saved in PlayerData, so rejoining never pays it again. Every id in
-- Config.Invites.ReferralRewardIds that is a Wardrobe item (the Buddy Cap) is granted through
-- Wardrobe.Grant; the Buddy Burger is still waiting for a later milestone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)
local Wardrobe = require(script.Parent.Wardrobe)

local Referrals = {}

-- Studio can't fake invite join data, so in Studio a server-side attribute stands in for it:
--   game.Players.Player1:SetAttribute("StudioFakeReferrerId", 12345)
local STUDIO_FAKE_ATTRIBUTE = "StudioFakeReferrerId"

local checked: { [Player]: boolean } = {}

-- Gives the Wardrobe items of the referral reward. Safe to repeat: owned items stay owned.
local function grantItems(player: Player)
	for _, id in Config.Invites.ReferralRewardIds do
		if Wardrobe.IsItem(id) then
			Wardrobe.Grant(player, id)
		end
	end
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
	end)
end

return table.freeze(Referrals)
