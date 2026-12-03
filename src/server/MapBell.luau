--!strict
-- Plaza bell (issue #335): ring it for a short, free sparkle on your character. The client sends
-- no arguments; the server checks the character is at the bell (whose spot it works out itself)
-- and a per-player cooldown. The sparkle is cosmetic only: no coins, items or stats.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapBoardsMath = require(ReplicatedStorage.Shared.MapBoardsMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local RemoteGuard = require(script.Parent.RemoteGuard)

local CFG = Config.MapBoards

local MapBell = {}

local lastRing: { [Player]: number } = {}

local function rootOf(player: Player): BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return humanoid.RootPart
end

function MapBell.Init()
	Players.PlayerRemoving:Connect(function(player: Player)
		lastRing[player] = nil
	end)
	-- RemoteGuard allows 1 request/s; the cooldown below is the real limit.
	RemoteGuard.On(RemoteNames.RingBell, 1, function(...: any): boolean
		return select("#", ...) == 0
	end, function(player: Player)
		local root = rootOf(player)
		local now = os.clock()
		if not root or not MapBoardsMath.CanRing(root.Position, lastRing[player], now) then
			return
		end
		lastRing[player] = now
		local old = root:FindFirstChild("BellSparkle")
		if old then
			old:Destroy()
		end
		local sparkle = Instance.new("Sparkles")
		sparkle.Name = "BellSparkle"
		sparkle.SparkleColor = Config.BlobGuide.BeamColor
		sparkle.Parent = root
		Debris:AddItem(sparkle, CFG.SparkleSeconds)
	end)
end

return MapBell
