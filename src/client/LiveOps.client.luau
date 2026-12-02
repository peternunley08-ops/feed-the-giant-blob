--!strict
-- LiveOps screens: the What's new card, the Giant Feast banner, Mega POP Hour, and admin Feast.
-- The server decides who sees the card, who is an admin and when a Feast runs; this script
-- only draws what the server's attributes say.

local ContextActionService = game:GetService("ContextActionService")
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

local WHATS_NEW_CLOSE_ACTION = "LiveOpsWhatsNewClose"
local CARD_WIDTH = 380
local CARD_TOP = 60
local CARD_BOTTOM = 64
local LINE_HEIGHT = 44
local BUTTON_FEEDBACK_SECONDS = 2
local ORANGE = Color3.fromRGB(255, 140, 90)
local DARK = Color3.fromRGB(40, 30, 60)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "LiveOps"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = playerGui

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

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

-- The open What's new card, so the popup queue can hide it while a panel is open.
local whatsNewCard: Frame? = nil
local bindWhatsNewClose: (() -> ())? = nil

local function suspendWhatsNew(isSuspended: boolean)
	local open = whatsNewCard
	if not open then
		return
	end
	open.Visible = not isSuspended
	if isSuspended then
		ContextActionService:UnbindAction(WHATS_NEW_CLOSE_ACTION)
	elseif bindWhatsNewClose then
		bindWhatsNewClose()
	end
end

local function drawWhatsNew()
	local lines = Config.LiveOps.WhatsNew
	local height = CARD_TOP + #lines * LINE_HEIGHT + CARD_BOTTOM
	local card = Instance.new("Frame")
	card.Name = "WhatsNew"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	-- Fits small phone screens: never wider than 90% of the screen.
	card.Size = UDim2.new(0.9, 0, 0, height)
	card.BackgroundColor3 = DARK
	card.Parent = gui
	round(card, 16)
	local widthLimit = Instance.new("UISizeConstraint")
	widthLimit.MaxSize = Vector2.new(CARD_WIDTH, height)
	widthLimit.Parent = card

	local title = label(
		card,
		"What's new in v" .. Config.Version,
		UDim2.new(1, -24, 0, 40),
		UDim2.fromOffset(12, 12)
	)
	title.TextColor3 = ORANGE
	for index, line in lines do
		local bullet = label(
			card,
			"• " .. line,
			UDim2.new(1, -32, 0, LINE_HEIGHT - 6),
			UDim2.fromOffset(16, CARD_TOP + (index - 1) * LINE_HEIGHT)
		)
		bullet.TextXAlignment = Enum.TextXAlignment.Left
	end

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -12)
	close.Size = UDim2.fromOffset(160, 44)
	close.BackgroundColor3 = ORANGE
	close.Font = Enum.Font.FredokaOne
	close.TextScaled = true
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Text = "Got it!"
	close.Parent = card
	round(close, 12)
	local closed = false
	local function closeCard()
		if closed then
			return
		end
		closed = true
		ContextActionService:UnbindAction(WHATS_NEW_CLOSE_ACTION)
		card:Destroy()
	end
	card.Destroying:Connect(function()
		closed = true
		ContextActionService:UnbindAction(WHATS_NEW_CLOSE_ACTION)
		if whatsNewCard == card then
			whatsNewCard = nil
			bindWhatsNewClose = nil
		end
		PopupQueue.Closed("WhatsNew")
	end)
	local function bindClose()
		ContextActionService:BindActionAtPriority(WHATS_NEW_CLOSE_ACTION, function(_, inputState)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			closeCard()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	end
	bindClose()
	whatsNewCard = card
	bindWhatsNewClose = bindClose
	close.Activated:Connect(closeCard)
end

-- The card waits its turn in the join popup queue, and shows once per session.
local cardShown = false
local function showWhatsNew()
	if cardShown or player:GetAttribute("WhatsNewVersion") ~= Config.Version then
		return
	end
	cardShown = true
	PopupQueue.Request("WhatsNew", drawWhatsNew, nil, suspendWhatsNew)
end

-- The feast banner shares the top stack with the other notices.
local touch = UserInputService.TouchEnabled
local bannerHeight = if touch then Config.Ui.TouchEventChipPx else 44
local banner = label(PopupQueue.TopBanners(), "", UDim2.new(1, 0, 0, bannerHeight), UDim2.new())
banner.Name = "FeastBanner"
banner.LayoutOrder = 22
banner.BackgroundTransparency = 0.1
banner.BackgroundColor3 = ORANGE
banner.Visible = false
round(banner, 12)
local bannerLimit = Instance.new("UISizeConstraint")
bannerLimit.MaxSize = Vector2.new(if touch then Config.Ui.TouchEventWidthPx else 340, bannerHeight)
bannerLimit.Parent = banner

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
		banner.BackgroundColor3 = ORANGE
		banner.Visible = true
		local whole = math.ceil(feastLeft)
		if whole ~= lastBannerSeconds then
			lastBannerSeconds = whole
			local title = if touch
				then "Feast  %dx growth  %d:%02d"
				else "GIANT FEAST! %dx growth %d:%02d"
			banner.Text = title:format(Config.LiveOps.FeastMassMultiplier, whole // 60, whole % 60)
		end
	elseif hourLeft > 0 and hourLeft == hourLeft and hourLeft ~= math.huge then
		setBannerMode("mega_active")
		banner.BackgroundColor3 = MEGA_POP_PURPLE
		banner.Visible = true
		local whole = math.ceil(hourLeft)
		if whole ~= lastBannerSeconds then
			lastBannerSeconds = whole
			banner.Text = ("MEGA POP HOUR! %d:%02d left"):format(whole // 60, whole % 60)
		end
	elseif NewYearMath.IsNewYearDay(now) then
		setBannerMode("new_year")
		banner.BackgroundColor3 = ORANGE
		banner.Visible = true
		banner.Text = Config.NewYear.BannerText
	elseif untilHour > 0 and untilHour <= teaseSeconds then
		local countdown = Schedule.FormatCountdown(untilHour)
		if countdown then
			setBannerMode("mega_tease")
			banner.BackgroundColor3 = MEGA_POP_PURPLE
			banner.Visible = true
			local value = "Mega POP Hour in " .. countdown
			if banner.Text ~= value then
				lastBannerSeconds = -1
				banner.Text = value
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

	local button = Instance.new("TextButton")
	button.Name = "AdminFeast"
	button.AnchorPoint = Vector2.new(1, 0)
	-- Top-right corner, stacked over Wake Gloop: clear of the phone thumbstick, hotbar and Wardrobe column.
	button.Position = UDim2.new(1, -8, 0, 4)
	button.Size = UDim2.fromOffset(100, 36)
	button.BackgroundColor3 = DARK
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = ORANGE
	button.Text = "Start Feast"
	button.Parent = gui
	round(button, 10)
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
		button.Text = "Start Feast"
		busy = false
	end)
end

player:GetAttributeChangedSignal("WhatsNewVersion"):Connect(showWhatsNew)
player:GetAttributeChangedSignal("LiveOpsAdmin"):Connect(function()
	task.spawn(showAdminButton)
end)
showWhatsNew()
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
	toast.BackgroundTransparency = 0.12
	toast.BackgroundColor3 = MEGA_POP_PURPLE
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
