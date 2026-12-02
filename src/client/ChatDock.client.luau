--!strict
-- Keep PC chat compact at top-left so it never reaches the mid-left menu dock below it.
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

if UserInputService.TouchEnabled then
	return
end

local config = TextChatService:WaitForChild("ChatWindowConfiguration", 10)
if config and config:IsA("ChatWindowConfiguration") then
	config.VerticalAlignment = Enum.VerticalAlignment.Top
	config.HeightScale = 0.28
end
