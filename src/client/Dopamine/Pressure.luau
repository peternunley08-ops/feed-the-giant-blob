--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.PopImpact)
local Settings = Config.Dopamine
local Pressure = {}

function Pressure.Amount(fullness: number): number?
	if Settings.Enabled and fullness >= Settings.PressureStarts then
		return math.clamp(
			(fullness - Settings.PressureStarts) / (1 - Settings.PressureStarts),
			0,
			1
		)
	end
	return nil
end

function Pressure.Meter(fill: Frame): (boolean) -> ()
	if not Settings.Enabled then
		return function() end
	end
	local stripes = Instance.new("Frame")
	stripes.Name = "PressureStripes"
	stripes.Size = UDim2.fromScale(1, 1)
	stripes.BackgroundColor3 = Color3.new(1, 1, 1)
	stripes.BorderSizePixel = 0
	stripes.Visible = false
	stripes.Parent = fill

	local gradient = Instance.new("UIGradient")
	gradient.Color = Settings.StripeColors
	gradient.Rotation = Settings.StripeTilt
	gradient.Offset = Vector2.new(-Settings.StripeTravel, 0)
	gradient.Parent = stripes
	stripes.BackgroundTransparency = 1 - Settings.StripeOpacity.Min

	local repeatPulse = TweenInfo.new(
		Settings.StripeSeconds,
		Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut,
		-1,
		true
	)
	local slide = TweenService:Create(gradient, repeatPulse, {
		Offset = Vector2.new(Settings.StripeTravel, 0),
	})
	local pulse = TweenService:Create(stripes, repeatPulse, {
		BackgroundTransparency = 1 - Settings.StripeOpacity.Max,
	})
	stripes.Destroying:Once(function()
		slide:Destroy()
		pulse:Destroy()
	end)
	return function(active: boolean)
		if active == stripes.Visible then
			return
		end
		stripes.Visible = active
		if active and not PopImpact.ReducedMotion() then
			slide:Play()
			pulse:Play()
		else
			slide:Cancel()
			pulse:Cancel()
			stripes.BackgroundTransparency = 1 - Settings.StripeOpacity.Min
			gradient.Offset = Vector2.new(-Settings.StripeTravel, 0)
		end
	end
end

function Pressure.Sweat(body: Part): ParticleEmitter
	local sweat = Instance.new("ParticleEmitter")
	sweat.Name = "SweatDrops"
	sweat.Texture = "rbxasset://textures/particles/smoke_main.dds"
	sweat.Color = ColorSequence.new(Settings.SweatColor)
	sweat.Size = Settings.SweatSize
	sweat.Squash = NumberSequence.new(Settings.SweatStretch)
	sweat.Orientation = Enum.ParticleOrientation.VelocityParallel
	sweat.EmissionDirection = Enum.NormalId.Top
	sweat.SpreadAngle = Settings.SweatSpread
	sweat.Acceleration = -Vector3.yAxis * Settings.SweatGravity
	sweat.Speed = Settings.SweatSpeed
	sweat.Lifetime = Settings.SweatLifetime
	sweat.Transparency = NumberSequence.new(0, 1)
	sweat.Enabled = false
	sweat.Parent = body
	return sweat
end

return table.freeze(Pressure)
