--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopupQueue = require(script.Parent.PopupQueue)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

local playerGui = Startup.Wait(Players.LocalPlayer, "PlayerGui", "FeedbackUI")
local hud = Startup.Wait(playerGui, "BlobHUD", "FeedbackUI")
if not hud or not hud:IsA("ScreenGui") then
	return
end

local button = StoreUI.AddButton(hud, "✎", "blue")
button.Name = "GiveFeedback"
UiStyle.Round(button)
local moreButton = Instance.new("TextButton")
moreButton.Name = "GiveFeedbackMore"
moreButton.Text = "Give Feedback"
UiStyle.DockMenu(hud, moreButton, "Feedback", "blue")
UiStyle.BindTopbarFeedback(hud, button, moreButton)

local notice = Instance.new("TextLabel")
notice.Name = "FeedbackNotice"
notice.Size = UDim2.fromOffset(200, Config.Ui.TouchEventChipPx)
notice.BackgroundColor3 = UiStyle.Ink
notice.TextColor3 = Color3.new(1, 1, 1)
notice.Font = UiStyle.Font
notice.TextSize = 14
notice.Text = "Feedback is unavailable right now."
notice.LayoutOrder = 37
notice.Visible = false
UiStyle.Round(notice)
notice.Parent = PopupQueue.TopBanners()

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
		notice.Visible = true
		task.wait(Config.Ui.FeedbackErrorSeconds)
		notice.Visible = false
	end
	prompting = false
end

button.Activated:Connect(prompt)
moreButton.Activated:Connect(prompt)
