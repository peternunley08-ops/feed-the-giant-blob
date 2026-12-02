--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Worlds live on the holiday maps; they are off when the season is (see server Worlds.Init).
if require(ReplicatedStorage.Shared.Config).Season.Christmas then
	require(script.Parent.WorldGates).Init()
end
