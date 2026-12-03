--!strict

local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

local playerGui = Startup.Wait(Players.LocalPlayer, "PlayerGui", "FeedbackUI")
local hud = Startup.Wait(playerGui, "BlobHUD", "FeedbackUI")
if not hud or not hud:IsA("ScreenGui") then
	return
end

local button = StoreUI.AddButton(hud, "Feedback", "blue")
button.Name = "GiveFeedback"
local moreButton = Instance.new("TextButton")
moreButton.Name = "GiveFeedbackMore"
moreButton.Text = "Give Feedback"
UiStyle.DockMenu(hud, moreButton, "Feedback", "blue")
UiStyle.BindTopbarFeedback(hud, button, moreButton)

-- Roblox owns the dialog and sends notes to Creator Dashboard → Audience → Feedback.
local prompting = false
local function prompt()
	if prompting then
		return
	end
	prompting = true
	local ok = pcall(function()
		SocialService:PromptFeedbackSubmissionAsync()
	end)
	if not ok then
		button.Text = "Try again"
		moreButton.Text = "Try again"
		task.wait(2)
		button.Text = "Feedback"
		moreButton.Text = "Give Feedback"
	end
	prompting = false
end

button.Activated:Connect(prompt)
moreButton.Activated:Connect(prompt)
