--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdventMath = require(ReplicatedStorage.Shared.AdventMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Wardrobe = require(script.Parent.Wardrobe)

local Advent = {}

local function publish(player: Player)
	local data = PlayerData.Get(player)
	if data then
		local progress = data.AdventDoors
		player:SetAttribute("AdventMask", progress.Mask)
		player:SetAttribute("AdventGiftClaimed", progress.GiftClaimed)
		player:SetAttribute("AdventYear", progress.Year)
	end
end

function Advent.Init()
	if not Config.Season.Christmas then
		return
	end

	local remote = ReplicatedStorage.Remotes[RemoteNames.ClaimAdvent] :: RemoteEvent
	RemoteGuard.On(RemoteNames.ClaimAdvent, Config.Season.Advent.ClaimsPerSecond, function(...)
		local day = ...
		return select("#", ...) == 1
			and typeof(day) == "number"
			and day % 1 == 0
			and day >= 1
			and day <= AdventMath.GiftDay
	end, function(player: Player, requestedDay: number)
		local testTime = if RunService:IsStudio()
			then workspace:GetAttribute("StudioAdventTime")
			else nil
		local year, day =
			AdventMath.Date(if typeof(testTime) == "number" then testTime else os.time())
		local data = PlayerData.Get(player)
		if not data or day ~= requestedDay then
			return
		end

		local progress = data.AdventDoors
		if year < progress.Year then
			return
		elseif year > progress.Year then
			progress = { Year = year, Mask = 0, GiftClaimed = false }
		end

		local gift = requestedDay == AdventMath.GiftDay
		local eligible = if gift
			then AdventMath.CanClaimGift(day, progress.Mask, progress.GiftClaimed)
			else not AdventMath.IsOpened(progress.Mask, requestedDay)
		local coins, cosmetic = AdventMath.Reward(requestedDay)
		if not eligible or not coins or (cosmetic and not Wardrobe.IsItem(cosmetic)) then
			return
		end
		-- These grants do not yield, so the reward and marker reach the same save.
		if not PlayerData.AddCash(player, coins) then
			return
		end
		if cosmetic then
			Wardrobe.Grant(player, cosmetic)
		end
		if gift then
			progress.GiftClaimed = true
		else
			progress.Mask = AdventMath.Open(progress.Mask, requestedDay)
		end
		data.AdventDoors = progress
		PlayerData.Save(player)
		publish(player)
		remote:FireClient(player, requestedDay)
	end)

	PlayerData.ProfileLoaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end
end

return table.freeze(Advent)
