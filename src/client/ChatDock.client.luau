--!strict
-- Dock PC chat bottom-left so top-left stays open for the HUD and left menu dock.
-- Phones keep Roblox's default spot: bottom-left is the movement thumbstick there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

if UserInputService.TouchEnabled then
	return
end

local config = TextChatService:WaitForChild("ChatWindowConfiguration", 10)
if config and config:IsA("ChatWindowConfiguration") then
	config.VerticalAlignment = Enum.VerticalAlignment.Bottom
	config.HorizontalAlignment = Enum.HorizontalAlignment.Left
	config.HeightScale = Config.Ui.PcChatHeightScale
end
