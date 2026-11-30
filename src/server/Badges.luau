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

-- Marks the badge before any yield so a join check and a POP cannot both award it; a failed award retries next session.
local function tryMilestone(player: Player, milestone: string)
	local badgeId = BadgesMath.BadgeId(Config.Badges, milestone)
	local cache = cacheFor(player)
	if not BadgesMath.ShouldAward(badgeId) or cache[badgeId] then
		return
	end
	cache[badgeId] = true
	local ok, has = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badgeId)
	if ok and has == true then
		return
	end
	pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badgeId)
end

-- Reads the save now, then awards in a new thread so POP and daily-claim never wait on web calls.
function Badges.CheckMilestones(player: Player, data: PlayerData.Data)
	local earned: { string } = {}
	if data.Pops >= 1 then
		table.insert(earned, "FirstPop")
	end
	if data.Pops >= 100 then
		table.insert(earned, "Pop100")
	end
	if
		typeof(data.TiersUnlocked) == "table"
		and BadgesMath.AllTiersUnlocked(data.TiersUnlocked, Config.BlobTiers)
	then
		table.insert(earned, "AllTiers")
	end
	if
		typeof(data.DexClaimedRows) == "table" and BadgesMath.AnyDexRowClaimed(data.DexClaimedRows)
	then
		table.insert(earned, "DexRowClaimed")
	end
	-- The streak wraps to 1 after day 7, so the day-7 hat also proves it for older saves.
	local hasDay7Hat = typeof(data.Cosmetics) == "table"
		and data.Cosmetics[Config.DailyDay7HatId] == true
	if BadgesMath.StreakDay7(data.DailyStreak, #Config.DailyRewards) or hasDay7Hat then
		table.insert(earned, "StreakDay7")
	end
	if #earned == 0 then
		return
	end
	task.spawn(function()
		for _, milestone in earned do
			tryMilestone(player, milestone)
		end
	end)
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
