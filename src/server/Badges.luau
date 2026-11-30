--!strict
-- Awards Roblox badges on server milestones. Pete creates badges in Creator Hub and pastes IDs into Config.Badges.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BadgesMath = require(ReplicatedStorage.Shared.BadgesMath)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Badges = {}

local hasCache: { [Player]: { [number]: boolean } } = {}

local function cacheFor(player: Player): { [number]: boolean }
	local cache = hasCache[player]
	if not cache then
		cache = {}
		hasCache[player] = cache
	end
	return cache
end

local function alreadyHas(player: Player, badgeId: number): boolean
	local cache = cacheFor(player)
	local cached = cache[badgeId]
	if cached ~= nil then
		return cached
	end
	local ok, has = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badgeId)
	has = ok and has == true
	cache[badgeId] = has
	return has
end

local function tryMilestone(player: Player, milestone: string)
	local badgeId = BadgesMath.BadgeId(Config.Badges, milestone)
	if not BadgesMath.ShouldAward(badgeId) or alreadyHas(player, badgeId) then
		return
	end
	local ok = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badgeId)
	if ok then
		cacheFor(player)[badgeId] = true
	end
end

function Badges.CheckMilestones(player: Player, data: PlayerData.Data)
	if data.Pops >= 1 then
		tryMilestone(player, "FirstPop")
	end
	if data.Pops >= 100 then
		tryMilestone(player, "Pop100")
	end
	if BadgesMath.AllTiersUnlocked(data.TiersUnlocked, Config.BlobTiers) then
		tryMilestone(player, "AllTiers")
	end
	if BadgesMath.AnyDexRowClaimed(data.DexClaimedRows) then
		tryMilestone(player, "DexRowClaimed")
	end
	if BadgesMath.StreakDay7(data.DailyStreak, #Config.DailyRewards) then
		tryMilestone(player, "StreakDay7")
	end
end

function Badges.Init()
	PlayerData.ProfileLoaded:Connect(function(player: Player)
		local data = PlayerData.Get(player)
		if data then
			task.defer(Badges.CheckMilestones, player, data)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		hasCache[player] = nil
	end)
end

return Badges
