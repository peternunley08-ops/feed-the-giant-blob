--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local FloatLabel = require(script.Parent.FloatLabel)
local SoundFx = require(script.Parent.Parent.SoundFx)
local PopImpact = require(script.Parent.PopImpact)
local CameraFx = require(script.Parent.CameraFx)
local Settings = Config.Dopamine
local SuperBite = {}

local anchor: Attachment? = nil
local emitter: ParticleEmitter? = nil

function SuperBite.HelpText(): string
	return ("%g%% chance of a free Super Bite for x%g growth."):format(
		Settings.CritChance * 100,
		Settings.CritGrowth
	)
end

function SuperBite.Play(position: Vector3)
	if not Settings.Enabled then
		return
	end
	local point, stars = anchor, emitter
	if not point or not point.Parent or not stars or not stars.Parent then
		point = Instance.new("Attachment")
		point.Name = "SuperBite"
		point.Parent = workspace.Terrain
		stars = Instance.new("ParticleEmitter")
		stars.Enabled = false
		stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		stars.Color = ColorSequence.new(Settings.CritColor)
		stars.Speed = Settings.CritSpeed
		stars.Lifetime = Settings.CritLife
		stars.Size = Settings.CritSize
		stars.SpreadAngle = Settings.CritSpread
		stars.Parent = point
		anchor, emitter = point, stars
	end
	point.WorldPosition = position
	local starsCount = Settings.CritStars
	if PopImpact.ReducedMotion() then
		starsCount = math.max(1, math.floor(starsCount * 0.25))
	end
	stars:Emit(starsCount)
	FloatLabel.Show(
		position + Vector3.yAxis * Settings.CritLabelLift,
		("SUPER BITE! x%g"):format(Settings.CritGrowth),
		Settings.CritColor
	)
	SoundFx.Play("TierSparkle", position, nil, Settings.CritPitch)
	CameraFx.Add(Config.CameraFx.Crit)
end

return table.freeze(SuperBite)
