--!strict
local Players = game:GetService("Players")

local VillageTreeFx = require(script.Parent.VillageTreeFx)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local cleanup = VillageTreeFx.Init(playerGui)
if cleanup then
	playerGui.Destroying:Connect(cleanup)
end
