--!strict
--[[
Walk-Fed Leash Blobs HUD (issue #245). Display only: the server owns the charge and the burst and
publishes them as the LeashCharge (0 to 1) and LeashDeliveryId (counts up) player attributes.

Placement: a 224 x 26 pill in PopupQueue.TopBanners (LayoutOrder 14, centered with the other top
banners), hidden whenever any menu panel is open or while LeashCharge == 0.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudController = require(script.Parent.HudController)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)

local player = Players.LocalPlayer
local LeashChargeUI = {}

local BACKGROUND = Color3.fromRGB(30, 24, 56)
local FILL = Color3.fromRGB(255, 140, 200)
local FULL = Color3.fromRGB(255, 214, 92)
local SPARKLES = 24
local POP_SECONDS = 1.2

-- A "Delivery!" pop and a sparkle burst on the player's own blob.
local function celebrate()
	local body = HudController.FindBlob(player)
	if not body then
		return
	end
	SoundFx.Play("CoinDing", body.Position)

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Rate = 0
	sparkles.Lifetime = NumberRange.new(0.6, 1)
	sparkles.Speed = NumberRange.new(8, 16)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Size = NumberSequence.new(0.8, 0)
	sparkles.Color = ColorSequence.new(FILL, FULL)
	sparkles.LightEmission = 1
	sparkles.Parent = body
	sparkles:Emit(SPARKLES)
	Debris:AddItem(sparkles, POP_SECONDS)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 36)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, body.Size.Y / 2 + 2, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = "Delivery!"
	label.TextColor3 = FULL
	label.TextStrokeColor3 = BACKGROUND
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.Parent = billboard
	billboard.Parent = player:WaitForChild("PlayerGui")
	TweenService:Create(
		billboard,
		TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = billboard.StudsOffsetWorldSpace + Vector3.new(0, 4, 0) }
	):Play()
	TweenService
		:Create(
			label,
			TweenInfo.new(POP_SECONDS),
			{ TextTransparency = 1, TextStrokeTransparency = 1 }
		)
		:Play()
	Debris:AddItem(billboard, POP_SECONDS)
end

function LeashChargeUI.Init()
	local meter = Instance.new("Frame")
	meter.Name = "LeashMeter"
	meter.LayoutOrder = 14
	meter.Size = UDim2.fromOffset(224, 26)
	meter.BackgroundColor3 = BACKGROUND
	meter.BackgroundTransparency = 0.1
	meter.BorderSizePixel = 0
	meter.Visible = false
	meter.Parent = PopupQueue.TopBanners()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 13)
	corner.Parent = meter
	local glow = Instance.new("UIStroke")
	glow.Color = FULL
	glow.Thickness = 0
	glow.Parent = meter

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = FILL
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = meter
	local fillCorner = corner:Clone()
	fillCorner.Parent = fill

	local caption = Instance.new("TextLabel")
	caption.Position = UDim2.fromOffset(6, 0)
	caption.Size = UDim2.new(1, -12, 1, 0)
	caption.BackgroundTransparency = 1
	caption.Font = Enum.Font.GothamBold
	caption.TextColor3 = Color3.new(1, 1, 1)
	caption.TextScaled = true
	caption.Text = "Walk-feed charging..."
	local captionStroke = Instance.new("UIStroke")
	captionStroke.Color = BACKGROUND
	captionStroke.Thickness = 1.8
	captionStroke.Parent = caption
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.MinTextSize = 14
	limit.Parent = caption
	caption.Parent = meter

	local function refresh()
		local charge = player:GetAttribute("LeashCharge")
		local ratio = if typeof(charge) == "number" then math.clamp(charge, 0, 1) else 0
		meter.Visible = ratio > 0
		fill.Size = UDim2.fromScale(ratio, 1)
		local full = ratio >= 1
		fill.BackgroundColor3 = if full then FULL else FILL
		glow.Thickness = if full then 2 else 0
		caption.Text = if full then "Full! Take it to your blob!" else "Walk-feed charging..."
	end

	local lastDelivery = player:GetAttribute("LeashDeliveryId")
	player:GetAttributeChangedSignal("LeashCharge"):Connect(refresh)
	player:GetAttributeChangedSignal("LeashDeliveryId"):Connect(function()
		local id = player:GetAttribute("LeashDeliveryId")
		if typeof(id) == "number" and id ~= lastDelivery then
			lastDelivery = id
			celebrate()
		end
	end)
	refresh()
end

return LeashChargeUI
