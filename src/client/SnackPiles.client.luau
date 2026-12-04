--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Startup = require(script.Parent.Startup)

local folder = Startup.Wait(workspace, "SnackPiles", "SnackPiles")
local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "SnackPiles")
local request = Startup.Wait(remotes, RemoteNames.TargetSnackPile, "SnackPiles")
if not folder or not request or not request:IsA("RemoteEvent") then
	return
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	local pile = prompt.Parent
	if
		player == Players.LocalPlayer
		and prompt.Name == "SnackPilePrompt"
		and pile
		and pile.Parent == folder
	then
		request:FireServer(pile.Name)
	end
end)
