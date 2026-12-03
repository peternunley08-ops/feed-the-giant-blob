--!strict
-- LiveOps screens: the Giant Feast banner, Mega POP Hour, and admin Feast. (The update notes
-- live on the Welcome card now.)
-- The server decides who is an admin and when a Feast runs; this script
-- only draws what the server's attributes say.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local NewYearMath = require(ReplicatedStorage.Shared.NewYearMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Schedule = require(ReplicatedStorage.Shared.Schedule)
local PopupQueue = require(script.Parent.PopupQueue)
local Startup = require(script.Parent.Startup)
local FrenzyFx = require(script.Parent.FrenzyFx)
local UiStyle = require(script.Parent.UiStyle)

local BUTTON_FEEDBACK_SECONDS = 2

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "LiveOps"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = playerGui

local function label(parent: Instance, value: string, size: UDim2, position: UDim2): TextLabel
	local result = Instance.new("TextLabel")
	result.BackgroundTransparency = 1
	result.Size = size
	result.Position = position
	result.Font = Enum.Font.FredokaOne
	result.TextScaled = true
	result.TextWrapped = true
	result.TextColor3 = Color3.new(1, 1, 1)
	result.Text = value
	result.Parent = parent
	return result
end

-- The feast banner shares the top stack with the other notices.
local touch = UserInputService.TouchEnabled
local bannerHeight = if touch then Config.Ui.TouchEventChipPx else 38
local banner = Instance.new("Frame")
banner.Name = "FeastBanner"
banner.LayoutOrder = 22
banner.Size = UDim2.new(1, 0, 0, bannerHeight)
banner.BackgroundColor3 = Color3.new(1, 1, 1)
banner.BackgroundTransparency = 0
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = PopupQueue.TopBanners()
UiStyle.Round(banner)
UiStyle.Outline(banner)
local bannerGrad = UiStyle.Gradient(banner, "orange")
local bannerLimit = Instance.new("UISizeConstraint")
bannerLimit.MaxSize = Vector2.new(if touch then Config.Ui.TouchEventWidthPx else 340, bannerHeight)
bannerLimit.Parent = banner
local bannerText = label(banner, "", UDim2.new(1, -20, 1, -4), UDim2.fromOffset(10, 2))
bannerText.TextStrokeColor3 = UiStyle.Ink
bannerText.TextStrokeTransparency = 0

local MEGA_POP_PURPLE = Color3.fromRGB(143, 88, 255)

local lastBannerSeconds = -1
local lastBannerMode: string? = nil
local function setBannerMode(mode: string)
	if lastBannerMode ~= mode then
		lastBannerMode = mode
		lastBannerSeconds = -1
	end
end
local function hideBanner()
	banner.Visible = false
	lastBannerMode = nil
	lastBannerSeconds = -1
end
local function renderBanner()
	local now = workspace:GetServerTimeNow()
	local feastEndsAt = ReplicatedStorage:GetAttribute("FeastEndsAt")
	local feastLeft = if typeof(feastEndsAt) == "number" then feastEndsAt - now else 0
	local hourEndsAt = ReplicatedStorage:GetAttribute("MegaPopHourEndsAt")
	local hourLeft = if typeof(hourEndsAt) == "number" then hourEndsAt - now else 0
	local nextAt = ReplicatedStorage:GetAttribute("MegaPopHourNextAt")
	local untilHour = if typeof(nextAt) == "number" then nextAt - now else 0
	local teaseSeconds = Config.MegaPopHour.TeaseMinutes * 60
	if feastLeft > 0 and feastLeft == feastLeft and feastLeft ~= math.huge then
		setBannerMode("feast")
		UiStyle.SetGradient(bannerGrad, "orange")
		banner.Visible = true
		local whole = math.ceil(feastLeft)
		if whole ~= lastBannerSeconds then
			lastBannerSeconds = whole
			local title = if touch
				then "Feast  %dx growth  %d:%02d"
				else "GIANT FEAST! %dx growth %d:%02d"
			bannerText.Text =
				title:format(Config.LiveOps.FeastMassMultiplier, whole // 60, whole % 60)
		end
	elseif hourLeft > 0 and hourLeft == hourLeft and hourLeft ~= math.huge then
		setBannerMode("mega_active")
		UiStyle.SetGradient(bannerGrad, "purple")
		banner.Visible = true
		local whole = math.ceil(hourLeft)
		if whole ~= lastBannerSeconds then
			lastBannerSeconds = whole
			bannerText.Text = ("MEGA POP HOUR! %d:%02d left"):format(whole // 60, whole % 60)
		end
	elseif NewYearMath.IsNewYearDay(now) then
		setBannerMode("new_year")
		UiStyle.SetGradient(bannerGrad, "orange")
		banner.Visible = true
		bannerText.Text = Config.NewYear.BannerText
	elseif untilHour > 0 and untilHour <= teaseSeconds then
		local countdown = Schedule.FormatCountdown(untilHour)
		if countdown then
			setBannerMode("mega_tease")
			UiStyle.SetGradient(bannerGrad, "purple")
			banner.Visible = true
			local value = "Mega POP Hour in " .. countdown
			if bannerText.Text ~= value then
				lastBannerSeconds = -1
				bannerText.Text = value
			end
		else
			hideBanner()
		end
	else
		hideBanner()
	end
end

local adminButton: TextButton? = nil
local function showAdminButton()
	-- Hiding the button is a convenience; the server rejects non-admins on its own.
	if adminButton or player:GetAttribute("LiveOpsAdmin") ~= true then
		return
	end
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "LiveOps")
	local remote = Startup.Wait(remotes, RemoteNames.AdminFeast, "LiveOps")
	if adminButton or not remote or not remote:IsA("RemoteEvent") then
		return
	end

	local hud = Startup.Wait(playerGui, "BlobHUD", "LiveOps")
	if adminButton or not hud or not hud:IsA("ScreenGui") then
		return
	end
	local button = Instance.new("TextButton")
	button.Name = "AdminFeast"
	button.Text = "Feast"
	UiStyle.DockMenu(hud, button, "AdminFeast", "orange")
	adminButton = button

	local busy = false
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		remote:FireServer()
		button.Text = "Sent!"
		task.wait(BUTTON_FEEDBACK_SECONDS)
		button.Text = "Feast"
		busy = false
	end)
end

player:GetAttributeChangedSignal("LiveOpsAdmin"):Connect(function()
	task.spawn(showAdminButton)
end)
task.spawn(showAdminButton)
task.spawn(function()
	while banner.Parent do
		renderBanner()
		task.wait(Config.LiveOps.PollSeconds)
	end
end)

local lastHourId = ReplicatedStorage:GetAttribute("MegaPopHourId")
ReplicatedStorage:GetAttributeChangedSignal("MegaPopHourId"):Connect(function()
	local id = ReplicatedStorage:GetAttribute("MegaPopHourId")
	if typeof(id) ~= "number" or id == lastHourId then
		return
	end
	lastHourId = id
	local toast = label(
		PopupQueue.TopBanners(),
		Config.MegaPopHour.AnnounceMessage,
		UDim2.new(1, 0, 0, 34),
		UDim2.new()
	)
	toast.LayoutOrder = 31
	toast.BackgroundTransparency = 0
	toast.BackgroundColor3 = MEGA_POP_PURPLE
	toast.TextStrokeColor3 = UiStyle.Ink
	toast.TextStrokeTransparency = 0
	UiStyle.Round(toast)
	UiStyle.Outline(toast)
	local map = workspace:FindFirstChild("Map")
	local plaza = map and map:FindFirstChild("Plaza")
	if plaza and plaza:IsA("Model") then
		FrenzyFx.Confetti(plaza:GetPivot().Position + Vector3.yAxis * 6)
	end
	task.delay(Config.MegaPopHour.AnnounceSeconds, function()
		if toast.Parent then
			TweenService:Create(
				toast,
				TweenInfo.new(0.35),
				{ TextTransparency = 1, BackgroundTransparency = 1 }
			):Play()
			task.delay(0.35, function()
				toast:Destroy()
			end)
		end
	end)
end)
