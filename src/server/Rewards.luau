--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local SECONDS_PER_DAY = 24 * 60 * 60
local STREAK_RESET_SECONDS = 2 * SECONDS_PER_DAY
local Rewards = {}

local function updateDailyState(player: Player, data: PlayerData.Data, now: number): boolean
	local elapsed = now - data.LastDailyClaim
	if elapsed >= STREAK_RESET_SECONDS then
		data.DailyStreak = 0
	end
	local ready = data.LastDailyClaim == 0 or elapsed >= SECONDS_PER_DAY
	player:SetAttribute("DailyStreak", data.DailyStreak)
	player:SetAttribute("DailyReady", ready)
	return ready
end

local function claimDaily(player: Player)
	local data = PlayerData.Get(player)
	local now = os.time()
	if not data or not updateDailyState(player, data, now) then
		return
	end
	local streak = data.DailyStreak % #Config.DailyRewards + 1
	if PlayerData.AddCash(player, Config.DailyRewards[streak]) then
		data.DailyStreak = streak
		data.LastDailyClaim = now
		player:SetAttribute("DailyStreak", data.DailyStreak)
		player:SetAttribute("DailyReady", false)
	end
end

function Rewards.Init()
	RemoteGuard.On(RemoteNames.ClaimDaily, 1, function(...: any): boolean
		return select("#", ...) == 0
	end, claimDaily)

	local function refresh(player: Player)
		local data = PlayerData.Get(player)
		if data then
			updateDailyState(player, data, os.time())
		end
	end

	-- CashChanged fires when the profile is ready, so DailyReady is not nil for a second.
	PlayerData.CashChanged:Connect(refresh)
	for _, player in Players:GetPlayers() do
		refresh(player)
	end

	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				refresh(player)
			end
		end
	end)
end

return table.freeze(Rewards)
