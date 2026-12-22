--!strict
-- Trauma camera shake (overhaul 1.2). Big moments add trauma; the shake scales with
-- trauma squared and drains over time, so a Super Bite nudges the view, a combo milestone
-- jolts it, and a POP rocks it. One bound render step owns the offset and stays idle at 0.
-- Reduced Motion (PopImpact.ReducedMotion) turns it off.
--
-- The offset is applied after the default camera's own render step each frame. The default
-- camera rebuilds its CFrame from its own state every frame, so nothing accumulates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local TraumaMath = require(ReplicatedStorage.Shared.TraumaMath)
local PopImpact = require(script.Parent.PopImpact)

local Settings = Config.CameraFx
local BIND_NAME = "BlobCameraFx"

local CameraFx = {}
local trauma = 0
local seed = math.random() * 1000
local bound = false

local function step(dt: number)
	local camera = workspace.CurrentCamera
	trauma = TraumaMath.Decay(trauma, Settings.DecayPerSecond, dt)
	if trauma <= 0 then
		RunService:UnbindFromRenderStep(BIND_NAME)
		bound = false
		return
	end
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return -- cutscene cameras (PopCam, Trailer, cards) own the view
	end
	local shake = TraumaMath.Shake(trauma)
	local now = os.clock() * Settings.Frequency
	local maxAngle = math.rad(Settings.MaxAngleDeg) * shake
	local maxOffset = Settings.MaxOffsetStuds * shake
	local pitch = math.noise(seed, now) * maxAngle
	local yaw = math.noise(seed + 10, now) * maxAngle
	local roll = math.noise(seed + 20, now) * maxAngle
	local offset = Vector3.new(math.noise(seed + 30, now), math.noise(seed + 40, now), 0)
		* maxOffset
	camera.CFrame = camera.CFrame * CFrame.new(offset) * CFrame.Angles(pitch, yaw, roll)
end

function CameraFx.Add(amount: number)
	if amount <= 0 or PopImpact.ReducedMotion() then
		return
	end
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	trauma = TraumaMath.Add(trauma, amount)
	if not bound then
		bound = true
		RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	end
end

-- Adds the combo milestone kick when a bite takes the combo across 10, 25 or 50 hits.
function CameraFx.Combo(beforeHits: number, afterHits: number)
	local crossed = TraumaMath.ComboCrossed(beforeHits, afterHits, Settings.Combo)
	if crossed then
		CameraFx.Add(Settings.Combo[crossed])
	end
end

return table.freeze(CameraFx)
