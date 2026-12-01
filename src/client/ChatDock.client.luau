--!strict
-- On PC, dock the chat window bottom-left so it stops covering the Pops leaderboard and the
-- Boosts chip (top-left). Phones keep Roblox's default spot: bottom-left is the thumbstick there.
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

if UserInputService.TouchEnabled then
	return
end

local config = TextChatService:WaitForChild("ChatWindowConfiguration", 10)
if config and config:IsA("ChatWindowConfiguration") then
	config.VerticalAlignment = Enum.VerticalAlignment.Bottom
	-- Shorter window so it stays under the left-edge Biggest button (PlotVisit, from mid-height
	-- + 30 to + 74) on windows down to about 530 px tall.
	config.HeightScale = 0.6
end
