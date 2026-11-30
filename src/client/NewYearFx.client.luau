--!strict
-- New Year Blob Drop: on Jan 1 (Pacific) a few confetti bursts pop over the player every
-- ~30 s. Reuses FrenzyFx's confetti, so there are no new assets. Cosmetic only.
-- shortcut: bursts follow the player, not a fixed plaza spot; fine until the plaza gets a stage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local NewYearMath = require(ReplicatedStorage.Shared.NewYearMath)
local FrenzyFx = require(script.Parent.FrenzyFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local FX = Config.Performance
local BURST_GAP_SECONDS = 0.4
local BURST_HEIGHT = 35
local BURST_SPREAD = 20

local player = Players.LocalPlayer

-- SavedQualityLevel 0 is Automatic, which always plays; a manual level below the minimum skips the show.
local function qualityAllows(): boolean
	local ok, level = pcall(function()
		local gameSettings = UserSettings():GetService("UserGameSettings") :: UserGameSettings
		return gameSettings.SavedQualityLevel.Value
	end)
	return ok and (level == 0 or level >= FX.NewYearMinQualityLevel)
end

local function show(root: BasePart)
	local bursts = FX.NewYearBurstsPerShow
	if PopImpact.ReducedMotion() then
		bursts = math.max(1, math.floor(bursts * 0.25))
	end
	for _ = 1, bursts do
		if not root.Parent then
			return
		end
		local offset = Vector3.new(
			math.random(-BURST_SPREAD, BURST_SPREAD),
			BURST_HEIGHT,
			math.random(-BURST_SPREAD, BURST_SPREAD)
		)
		FrenzyFx.Confetti(root.Position + offset)
		task.wait(BURST_GAP_SECONDS)
	end
end

while true do
	task.wait(FX.NewYearBurstSeconds)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		root
		and root:IsA("BasePart")
		and NewYearMath.IsNewYearDay(workspace:GetServerTimeNow())
		and qualityAllows()
	then
		show(root)
	end
end
