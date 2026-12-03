--!strict
-- Home map areas (issue #337): one reward prompt per area, all year. Reuses the village stall
-- prompt (distance check, per-player cooldown, feedback limit); the client builds the look.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local HomeAreasLayout = require(ReplicatedStorage.Shared.HomeAreasLayout)
local HomeRaceMath = require(ReplicatedStorage.Shared.HomeRaceMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local VillageStallMath = require(ReplicatedStorage.Shared.VillageStallMath)
local BonusSources = require(script.Parent.BonusSources)
local PlayerData = require(script.Parent.PlayerData)
local VillageStalls = require(script.Parent.VillageStalls)

local HomeAreas = {}
local cfg = Config.HomeAreas

local function grantYum(player: Player): (boolean, string?)
	if not BonusSources.GrantYum(player, cfg.YumSeconds) then
		return false, "Yum boost already active!"
	end
	return true, string.format("Yum boost %ds", cfg.YumSeconds)
end

local function grantCoins(player: Player, data: PlayerData.Data): (boolean, string?)
	local coins =
		VillageStallMath.cookieCoins(data.Tier, cfg.CoinsPerTier, cfg.MinCoins, cfg.MaxCoins)
	if PlayerData.AddCash(player, coins) then
		return true, string.format("+%d coins", coins)
	end
	return false, nil
end

-- Blob Race Track: the start prompt stamps the time; the finish pays only for a real run.
local raceStartedAt: { [Player]: number } = {}

local function startRace(player: Player): (boolean, string?)
	raceStartedAt[player] = workspace:GetServerTimeNow()
	return false, "Go! Run to the finish flag!" -- false: the start prompt never cools down
end

local function finishRace(player: Player, data: PlayerData.Data): (boolean, string?)
	local race = cfg.Race
	local seconds = HomeRaceMath.runTime(
		raceStartedAt[player],
		workspace:GetServerTimeNow(),
		race.MinSeconds,
		race.MaxSeconds
	)
	raceStartedAt[player] = nil
	if not seconds then
		return false, "Start at the start flag, then run here!"
	end
	local granted, text = grantCoins(player, data)
	return granted, if granted then string.format("%.1fs! %s", seconds, text or "") else text
end

-- Snaps to the ground; spot.Y (from PromptOffset.Y) lifts a prompt onto a raised floor.
local function groundAt(spot: Vector3, surfaces: { Instance }): Vector3
	local heights = GroundSnap.sample({ spot }, surfaces)
	return Vector3.new(spot.X, (heights[1] or 0) + spot.Y, spot.Z)
end

function HomeAreas.Init()
	Players.PlayerRemoving:Connect(function(player)
		raceStartedAt[player] = nil
	end)
	local reward =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.DropReward) :: RemoteEvent
	local map = workspace:WaitForChild("Map")
	local surfaces: { Instance } = { workspace.Terrain, map:WaitForChild("Ground") }
	local folder = Instance.new("Folder")
	folder.Name = "HomeAreaPrompts"
	for _, area in cfg.List do
		local isYum = area.Reward == "Yum"
		local grant = if isYum then grantYum else grantCoins
		if area.Id == cfg.Race.Id then
			grant = finishRace
			VillageStalls.AddStall(
				folder,
				reward,
				cfg.Race.StartName,
				cfg.Race.StartAction,
				groundAt(HomeAreasLayout.baseCFrame(area) * cfg.Race.StartOffset, surfaces),
				0,
				"Notice", -- no coin sound: starting pays nothing
				startRace
			)
		end
		VillageStalls.AddStall(
			folder,
			reward,
			area.Name,
			area.Action,
			groundAt(HomeAreasLayout.promptPosition(area), surfaces),
			cfg.CooldownSeconds,
			if isYum then "GoldenSnack" else "CoinBag",
			grant
		)
	end
	folder.Parent = workspace
end

return table.freeze(HomeAreas)
