--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnowflakeHuntMath = require(ReplicatedStorage.Shared.SnowflakeHuntMath)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Wardrobe = require(script.Parent.Wardrobe)

local TAG = "SnowflakeHuntFlake"
local GOLD = Color3.fromRGB(255, 215, 90)

local positions: { Vector3 } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function publish(player: Player)
	local data = PlayerData.Get(player)
	if data then
		player:SetAttribute("SnowflakeMask", data.SnowflakeMask)
	end
end

local function tryCollect(player: Player, index: number): boolean
	local data = PlayerData.Get(player)
	local root = rootOf(player)
	local position = positions[index]
	if
		not data
		or not root
		or not position
		or SnowflakeHuntMath.isCollected(data.SnowflakeMask, index)
	then
		return false
	end
	if (root.Position - position).Magnitude > Config.SnowflakeHunt.CollectDistance then
		return false
	end
	if not PlayerData.AddCash(player, Config.SnowflakeHunt.CoinsPerFlake) then
		return false
	end
	data.SnowflakeMask = SnowflakeHuntMath.collect(data.SnowflakeMask, index)
	local done = SnowflakeHuntMath.isComplete(data.SnowflakeMask)
	if done and Wardrobe.IsItem(Config.SnowflakeHuntHatId) then
		Wardrobe.Grant(player, Config.SnowflakeHuntHatId)
	end
	PlayerData.Save(player)
	publish(player)(ReplicatedStorage.Remotes[RemoteNames.CollectSnowflake] :: RemoteEvent):FireClient(
		player,
		index,
		Config.SnowflakeHunt.CoinsPerFlake,
		done
	)
	return true
end

local function makeFlake(index: number, position: Vector3, parent: Instance)
	local part = Instance.new("Part")
	part.Name = "Snowflake" .. index
	part.Size = Vector3.new(1.8, 0.2, 1.8)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = true
	part.Material = Enum.Material.Neon
	part.Color = GOLD
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, index, 0)
	part:SetAttribute("FlakeIndex", index)
	CollectionService:AddTag(part, TAG)
	local light = Instance.new("PointLight")
	light.Brightness = 1
	light.Range = 10
	light.Color = GOLD
	light.Parent = part
	part.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		local toucher = character and Players:GetPlayerFromCharacter(character)
		if toucher then
			tryCollect(toucher, index)
		end
	end)
	part.Parent = parent
end

return table.freeze({
	Init = function()
		if not Config.Season.Christmas then
			return
		end
		positions = SnowflakeHuntMath.worldPositions(Config.Season.Village.Center)
		local map = workspace:WaitForChild("Map", 30)
		if not map then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "SnowflakeHunt"
		folder.Parent = map
		for index, position in positions do
			makeFlake(index, position, folder)
		end
		RemoteGuard.On(
			RemoteNames.CollectSnowflake,
			Config.SnowflakeHunt.ClaimsPerSecond,
			function(...)
				local index = ...
				return select("#", ...) == 1 and SnowflakeHuntMath.validIndex(index)
			end,
			function(player: Player, index: number)
				tryCollect(player, index)
			end
		)
		PlayerData.ProfileLoaded:Connect(publish)
		for _, player in Players:GetPlayers() do
			publish(player)
		end
	end,
})
