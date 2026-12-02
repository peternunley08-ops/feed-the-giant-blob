--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyMath = require(ReplicatedStorage.Shared.DailyMath)
local NewYearMath = require(ReplicatedStorage.Shared.NewYearMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SafeTick = require(script.Parent.SafeTick)
local Babies = require(script.Parent.Babies)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Wardrobe = require(script.Parent.Wardrobe)
local Badges = require(script.Parent.Badges)

local SECONDS_PER_DAY = 24 * 60 * 60
local STREAK_GRACE_SECONDS = 2 * SECONDS_PER_DAY
local STREAK_SAVER_SECONDS = 3 * SECONDS_PER_DAY

type StreakState = {
	ready: boolean,
	displayStreak: number,
	nextDay: number,
	resets: boolean,
	usesSaver: boolean,
}

local Rewards = {}
local claiming: { [Player]: boolean } = {}

local function refreshWeeklySavers(data: PlayerData.Data, now: number)
	local week = DailyMath.UtcWeekIndex(now)
	if data.StreakSaverWeek == 0 then
		data.StreakSaverWeek = week
	elseif week > data.StreakSaverWeek then
		data.StreakSavers = math.max(data.StreakSavers, Config.DailyWeeklySavers)
		data.StreakSaverWeek = week
	end
end

-- Pure streak evaluator: never mutates DailyStreak or consumes StreakSavers during polling.
local function evaluateStreak(data: PlayerData.Data, now: number): StreakState
	local rewardCount = #Config.DailyRewards
	local currentStreak = if data.DailyStreak == data.DailyStreak
		then math.max(0, math.floor(data.DailyStreak))
		else 0

	if data.LastDailyClaim == 0 then
		return {
			ready = true,
			displayStreak = 0,
			nextDay = 1,
			resets = false,
			usesSaver = false,
		}
	end

	local elapsed = now - data.LastDailyClaim
	local continuingNextDay = currentStreak % rewardCount + 1

	if elapsed < 0 or elapsed < SECONDS_PER_DAY then
		return {
			ready = false,
			displayStreak = currentStreak,
			nextDay = continuingNextDay,
			resets = false,
			usesSaver = false,
		}
	end

	if elapsed < STREAK_GRACE_SECONDS then
		return {
			ready = true,
			displayStreak = currentStreak,
			nextDay = continuingNextDay,
			resets = false,
			usesSaver = false,
		}
	end

	if elapsed < STREAK_SAVER_SECONDS and continuingNextDay > 1 and data.StreakSavers > 0 then
		return {
			ready = true,
			displayStreak = currentStreak,
			nextDay = continuingNextDay,
			resets = false,
			usesSaver = true,
		}
	end

	return {
		ready = true,
		displayStreak = 0,
		nextDay = 1,
		resets = true,
		usesSaver = false,
	}
end

-- Daily coins for the state's day; doubled (Config.NewYear) on New Year's Day, Pacific time.
local function rewardFor(state: StreakState, data: PlayerData.Data, now: number): number
	return DailyMath.ScaledReward(Config.DailyRewards[state.nextDay], data.Tier)
		* NewYearMath.GiftMultiplier(now)
end

local function syncAttributes(player: Player, data: PlayerData.Data, now: number): StreakState
	local state = evaluateStreak(data, now)
	local nextReward = rewardFor(state, data, now)
	local loginCount = DailyMath.SanitizeLoginCount(data.DailyLoginCount, data.DailyStreak)
	if data.DailyLoginCount ~= loginCount then
		data.DailyLoginCount = loginCount
	end
	local goalClaimed = data.DailyGoalClaimed == true
	data.DailyGoalClaimed = goalClaimed
	local nextAt = if state.ready or data.LastDailyClaim <= 0
		then 0
		else data.LastDailyClaim + SECONDS_PER_DAY
	player:SetAttribute("DailyStreak", state.displayStreak)
	player:SetAttribute("DailyReady", state.ready)
	player:SetAttribute("StreakSavers", data.StreakSavers)
	player:SetAttribute("DailyNextReward", nextReward)
	player:SetAttribute("DailyNextAt", nextAt)
	player:SetAttribute("DailyLoginCount", loginCount)
	player:SetAttribute("DailyGoalClaimed", goalClaimed)
	player:SetAttribute("GuaranteedMutation", data.GuaranteedMutation)
	return state
end

local function claimDaily(player: Player)
	if claiming[player] then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end

	local now = os.time()
	refreshWeeklySavers(data, now)
	local state = evaluateStreak(data, now)
	if not state.ready then
		syncAttributes(player, data, now)
		return
	end

	local reward = rewardFor(state, data, now)
	claiming[player] = true
	local paid = PlayerData.AddCash(player, reward)
	claiming[player] = nil
	if not paid then
		syncAttributes(player, data, now)
		return
	end

	if state.usesSaver then
		data.StreakSavers = math.max(0, data.StreakSavers - 1)
	end
	data.DailyLoginCount = DailyMath.SanitizeLoginCount(data.DailyLoginCount, data.DailyStreak) + 1
	data.DailyStreak = state.nextDay
	data.LastDailyClaim = now

	if state.nextDay == #Config.DailyRewards then
		data.GuaranteedMutation = true
		if typeof(data.Cosmetics) ~= "table" then
			data.Cosmetics = {}
		end
		data.Cosmetics[Config.DailyDay7HatId] = true
		Wardrobe.Grant(player, Config.DailyDay7HatId) -- unlocks it in the open Wardrobe now
	end

	local unlockedGoal = false
	if DailyMath.ShouldGrantGoal(data.DailyLoginCount, data.DailyGoalClaimed == true) then
		if Babies.GrantExclusiveBaby(player, Config.DailyGoal.BabyId, Config.DailyGoal.Rarity) then
			data.DailyGoalClaimed = true
			unlockedGoal = true
			PlayerData.Save(player)
		end
	end

	syncAttributes(player, data, now)
	Badges.CheckMilestones(player, data)
	player:SetAttribute("DailyLastClaimedDay", state.nextDay)
	player:SetAttribute("DailyLastClaimedCoins", reward)
	player:SetAttribute("DailyUsedSaver", state.usesSaver)
	player:SetAttribute("DailyLastUnlockedGoal", unlockedGoal)
	local claimedId = player:GetAttribute("DailyClaimedId")
	local nextClaimedId = if typeof(claimedId) == "number" then claimedId + 1 else 1
	player:SetAttribute("DailyClaimedId", nextClaimedId)
end

-- Studio-only helper for testing the 28-day goal progress and one-time unlock.
function Rewards.StudioSetLoginCount(player: Player, count: number, claimed: boolean?)
	if not RunService:IsStudio() then
		return
	end
	local data = PlayerData.Get(player)
	if not data or typeof(count) ~= "number" or count ~= count then
		return
	end
	data.DailyLoginCount = math.max(0, math.floor(count))
	if claimed ~= nil then
		data.DailyGoalClaimed = claimed == true
	end
	syncAttributes(player, data, os.time())
end

-- Studio-only helper for testing streak timing and weekly savers from the server command bar.
function Rewards.StudioSetLastClaim(player: Player, secondsAgo: number, savers: number?)
	if not RunService:IsStudio() then
		return
	end
	local data = PlayerData.Get(player)
	if not data or typeof(secondsAgo) ~= "number" or secondsAgo ~= secondsAgo then
		return
	end

	local now = os.time()
	refreshWeeklySavers(data, now)
	data.LastDailyClaim = now - math.floor(secondsAgo)
	if typeof(savers) == "number" and savers == savers then
		data.StreakSavers = math.max(0, math.floor(savers))
	end
	syncAttributes(player, data, now)
end

function Rewards.Init()
	RemoteGuard.On(RemoteNames.ClaimDaily, 1, function(...: any): boolean
		return select("#", ...) == 0
	end, claimDaily)

	local function refresh(player: Player)
		if claiming[player] then
			return
		end
		local data = PlayerData.Get(player)
		if data then
			local now = os.time()
			refreshWeeklySavers(data, now)
			syncAttributes(player, data, now)
		end
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		claiming[player] = nil
	end)

	-- CashChanged fires when the profile is ready, so DailyReady is not nil for a second.
	PlayerData.CashChanged:Connect(refresh)
	for _, player in Players:GetPlayers() do
		refresh(player)
	end

	task.spawn(function()
		while true do
			task.wait(1)
			SafeTick.Run("Rewards", function()
				for _, player in Players:GetPlayers() do
					refresh(player)
				end
			end)
		end
	end)
end

return table.freeze(Rewards)
