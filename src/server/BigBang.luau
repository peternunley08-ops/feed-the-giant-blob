--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local BigBang = {}

local function rebirth(player: Player)
	local data = PlayerData.Get(player)
	if not data or data.RainbowPops < 1 or not Blobs.CanRespawn(player) then
		return
	end

	-- Consume eligibility before publishing changes. This transaction does not yield.
	data.RainbowPops = 0
	data.Cash = Config.StartingCash
	data.FoodLevel = 1
	data.ArmLevel = 1
	data.Tier = 1
	data.Mass = 0
	data.BigBangs += 1
	local newShape = BlobMath.ShapeForBigBang(data.BigBangs)
	if not data.Shapes[newShape] then
		data.Shapes[newShape] = true
		data.Shape = newShape
	end

	Blobs.RespawnAfterBigBang(player)
	PlayerData.SyncBigBang(player, data)
	PlayerData.AddCash(player, 0)
	PlayerData.Save(player)
	player:SetAttribute("LastBigBangShape", data.Shape)
	player:SetAttribute(
		"BigBangEventId",
		(player:GetAttribute("BigBangEventId") :: number? or 0) + 1
	)
end

function BigBang.Init()
	RemoteGuard.On(RemoteNames.BigBang, Config.BigBangRateLimit, function(...)
		return select("#", ...) == 0
	end, rebirth)
	RemoteGuard.On(RemoteNames.SelectShape, Config.SelectShapeRateLimit, function(...)
		return select("#", ...) == 1 and typeof((...)) == "string"
	end, function(player, shape: string)
		local data = PlayerData.Get(player)
		if data and table.find(Config.BigBangShapes, shape) and data.Shapes[shape] == true then
			data.Shape = shape
			PlayerData.SyncBigBang(player, data)
			Blobs.SetShape(player, shape)
		end
	end)
end

function BigBang.StudioGrantRainbowPop(player: Player): boolean
	if not RunService:IsStudio() then
		return false
	end
	local data = PlayerData.Get(player)
	if not data then
		return false
	end
	data.RainbowPops += 1
	PlayerData.SyncBigBang(player, data)
	return true
end

return table.freeze(BigBang)
