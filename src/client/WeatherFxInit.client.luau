--!strict

local Players = game:GetService("Players")
local WeatherFx = require(script.Parent.WeatherFx)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
local cleanup = WeatherFx.Init(playerGui)
script.Destroying:Connect(cleanup)
