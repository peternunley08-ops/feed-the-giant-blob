--!strict
-- Stores what the server sends only to this player (server PrivateState.luau) as attributes on
-- the local player, so UI code reads it like any other attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Startup = require(script.Parent.Startup)

local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "PrivateState")
local remote = Startup.Wait(remotes, RemoteNames.PrivateState, "PrivateState")
if remote and remote:IsA("RemoteEvent") then
	remote.OnClientEvent:Connect(function(name: string, value: string | number)
		Players.LocalPlayer:SetAttribute(name, value)
	end)
end
