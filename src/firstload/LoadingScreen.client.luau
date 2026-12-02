--!strict
-- Loading screen (issue #269): replaces Roblox's default loader with a candy card, a bouncing
-- blob and one tip. Fades out once the game has loaded and our coins (leaderstats.Cash, made
-- by the server only after the save loads) have arrived, or after a safety timeout.
-- Cosmetic only; it is destroyed when it fades so it never blocks input.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

-- Constants live here, not in Config.luau: ReplicatedFirst runs before ReplicatedStorage has
-- replicated, so requiring Shared.Config could stall the very screen meant to cover the wait.
-- Colours and sizes match UiStyle / Config.Ui.
local INK = Color3.fromHex("2B1D4A")
local CREAM = Color3.fromHex("FFF8EA")
local GOLD_TOP = Color3.fromHex("FFE26A")
local GOLD_BOTTOM = Color3.fromHex("FFB724")
local BLOB_TOP = Color3.fromHex("52E58B")
local BLOB_BOTTOM = Color3.fromHex("20B45D")
local FONT = Enum.Font.FredokaOne
local STROKE_PX = 3
local CARD_RADIUS = 18
local CARD_MAX = Vector2.new(520, 380)
local DISPLAY_ORDER = 1000 -- above every game menu (highest today is 20)
local TIMEOUT_SECONDS = 12
local POLL_SECONDS = 0.1
local FADE_SECONDS = 0.5
local BOUNCE_SECONDS = 0.45
local TIPS = {
	"Throw food at your blob to make it grow!",
	"POP your blob when its meter is full!",
	"Buy bigger food in Upgrades!",
	"Shake the snow globes in the Books shop!",
	"Come back every day for a daily reward!",
}

local function reducedMotion(): boolean
	local ok, value = pcall(function(): any
		local gameSettings: any = UserSettings():GetService("UserGameSettings")
		return gameSettings.ReducedMotion
	end)
	return ok and value == true
end

local function round(parent: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function outline(parent: GuiObject)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = STROKE_PX
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

local function gradient(parent: GuiObject, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(top, bottom)
	g.Parent = parent
end

local function label(
	parent: Instance,
	text: string,
	height: number,
	order: number,
	maxPx: number
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.9, height)
	l.LayoutOrder = order
	l.Font = FONT
	l.Text = text
	l.TextColor3 = INK
	l.TextScaled = true
	l.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxPx
	limit.Parent = l
	l.Parent = parent
	return l
end

local function screen(name: string, insets: Enum.ScreenInsets, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = insets
	gui.DisplayOrder = order
	return gui
end

local function buildBlob(parent: Instance): Frame
	local blob = Instance.new("Frame")
	blob.Name = "Blob"
	blob.AnchorPoint = Vector2.new(0.5, 1)
	blob.Position = UDim2.fromScale(0.5, 1)
	blob.Size = UDim2.fromScale(0.75, 0.75)
	blob.BackgroundColor3 = Color3.new(1, 1, 1)
	round(blob, UDim.new(0.5, 0))
	outline(blob)
	gradient(blob, BLOB_TOP, BLOB_BOTTOM)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.25 -- a little wider than tall, like a squishy blob
	aspect.Parent = blob
	for _, x in { 0.34, 0.66 } do
		local eye = Instance.new("Frame")
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.Position = UDim2.fromScale(x, 0.4)
		eye.Size = UDim2.fromScale(0.16, 0.2)
		eye.BackgroundColor3 = Color3.new(1, 1, 1)
		round(eye, UDim.new(0.5, 0))
		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.58)
		pupil.Size = UDim2.fromScale(0.55, 0.55)
		pupil.BackgroundColor3 = INK
		round(pupil, UDim.new(0.5, 0))
		pupil.Parent = eye
		eye.Parent = blob
	end
	blob.Parent = parent
	return blob
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Backdrop covers the whole screen (notch included); the card sits in its own safe-area gui.
local backdropGui = screen("LoadingBackdrop", Enum.ScreenInsets.None, DISPLAY_ORDER)
local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = INK
backdrop.BorderSizePixel = 0
backdrop.Parent = backdropGui

local cardGui = screen("LoadingCard", Enum.ScreenInsets.CoreUISafeInsets, DISPLAY_ORDER + 1)
local card = Instance.new("CanvasGroup") -- one GroupTransparency tween fades every child
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromScale(0.86, 0.8)
card.BackgroundColor3 = CREAM
round(card, UDim.new(0, CARD_RADIUS))
outline(card)
local cap = Instance.new("UISizeConstraint")
cap.MaxSize = CARD_MAX
cap.Parent = card
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Vertical
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0.03, 0)
list.Parent = card
card.Parent = cardGui

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.fromScale(0.9, 0.24)
titleBar.LayoutOrder = 1
titleBar.BackgroundColor3 = Color3.new(1, 1, 1)
round(titleBar, UDim.new(0, CARD_RADIUS - 6))
outline(titleBar)
gradient(titleBar, GOLD_TOP, GOLD_BOTTOM)
titleBar.Parent = card
local title = label(titleBar, "Feed the Giant Blob", 0.8, 0, 44)
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.5)

local stage = Instance.new("Frame")
stage.Size = UDim2.fromScale(0.9, 0.42)
stage.LayoutOrder = 2
stage.BackgroundTransparency = 1
stage.Parent = card
local blob = buildBlob(stage)

label(card, TIPS[math.random(#TIPS)], 0.18, 3, 28)

backdropGui.Parent = playerGui
cardGui.Parent = playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()

local bounce: Tween? = nil
if not reducedMotion() then
	local hop = TweenService:Create(
		blob,
		TweenInfo.new(BOUNCE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1, true),
		{ Position = UDim2.fromScale(0.5, 0.8) }
	)
	hop:Play()
	bounce = hop
end

local function coinsArrived(): boolean
	local stats = player:FindFirstChild("leaderstats")
	return stats ~= nil and stats:FindFirstChild("Cash") ~= nil
end

local started = os.clock()
while not (game:IsLoaded() and coinsArrived()) and os.clock() - started < TIMEOUT_SECONDS do
	task.wait(POLL_SECONDS)
end

local fade = TweenInfo.new(FADE_SECONDS)
TweenService:Create(backdrop, fade, { BackgroundTransparency = 1 }):Play()
local cardFade = TweenService:Create(card, fade, { GroupTransparency = 1 })
cardFade:Play()
cardFade.Completed:Wait()
if bounce then
	bounce:Cancel()
end
backdropGui:Destroy()
cardGui:Destroy()
