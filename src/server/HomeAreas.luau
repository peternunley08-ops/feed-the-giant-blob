--!strict
-- Home map areas (issue #337): one reward prompt per area, all year. Reuses the village stall
-- prompt (distance check, per-player cooldown, feedback limit); the client builds the look.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local HomeAreasLayout = require(ReplicatedStorage.Shared.HomeAreasLayout)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local VillageStallMath = require(ReplicatedStorage.Shared.VillageStallMath)
local Babies = require(script.Parent.Babies)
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

-- Snaps to the ground; spot.Y (from PromptOffset.Y) lifts a prompt onto a raised floor.
local function groundAt(spot: Vector3, surfaces: { Instance }): Vector3
	local heights = GroundSnap.sample({ spot }, surfaces)
	return Vector3.new(spot.X, (heights[1] or 0) + spot.Y, spot.Z)
end

function HomeAreas.Init()
	local reward =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.DropReward) :: RemoteEvent
	local map = workspace:WaitForChild("Map")
	local surfaces: { Instance } = { workspace.Terrain, map:WaitForChild("Ground") }
	local folder = Instance.new("Folder")
	folder.Name = "HomeAreaPrompts"
	for _, area in cfg.List do
		local isYum = area.Reward == "Yum"
		local grant = if isYum then grantYum else grantCoins
		VillageStalls.AddStall(
			folder,
			reward,
			area.Name,
			area.Action,
			groundAt(HomeAreasLayout.promptPosition(area), surfaces),
			cfg.CooldownSeconds,
			if isYum then "GoldenSnack" else "CoinBag",
			function(player, data)
				local granted, message = grant(player, data)
				if granted and area.Shard and not data.HubAreasDone[area.Id] then
					data.HubAreasDone[area.Id] = true
					Babies.CheckMythic(player, data)
				end
				return granted, message
			end
		)
	end
	folder.Parent = workspace
end

return table.freeze(HomeAreas)
