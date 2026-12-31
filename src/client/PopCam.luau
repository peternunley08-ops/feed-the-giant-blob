--!strict
-- Frame the first and high-tier POPs on the same clock as the jelly and payout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local PopCam = {}

local player = Players.LocalPlayer
local settings = Config.PopCamera
local BIND_NAME = "PopCam"

local restoreCamera: (() -> ())? = nil

local function stop()
	local restore = restoreCamera
	if restore then
		restoreCamera = nil
		RunService:UnbindFromRenderStep(BIND_NAME)
		restore()
	end
end

function PopCam.Play(center: Vector3, height: number, tier: number, pops: number)
	local character = player.Character
	if not character or (pops ~= 1 and tier < settings.MinTier) or PopImpact.ReducedMotion() then
		return
	end
	local camera = workspace.CurrentCamera
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if
		restoreCamera
		or not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or player.Character ~= character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
	then
		return
	end

	local start = camera.CFrame
	local focus = camera.Focus
	local subject = camera.CameraSubject
	local cameraType = camera.CameraType
	local offset = start.Position - center
	local flatRadius = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local clearance = height * 0.5 + settings.Clearance
	if
		flatRadius < clearance
		or (start.Position - focus.Position).Magnitude < settings.Clearance
	then
		return
	end
	-- New-tier, tutorial and discovery banners all arrive together. Keep the
	-- face and confirmed reward readable until the camera returns.
	local banners = player.PlayerGui:FindFirstChild("TopBanners")
	local paused = if banners and banners:IsA("ScreenGui") and banners.Enabled then banners else nil
	if paused then
		paused.Enabled = false
	end
	restoreCamera = function()
		if paused and paused.Parent then
			paused.Enabled = true
		end
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CFrame = start
			camera.Focus = focus
			if subject and subject.Parent then
				camera.CameraSubject = subject
			end
			camera.CameraType = cameraType
		end
	end
	local startTime = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable

	local baseAngle = math.atan2(offset.Z, offset.X)
	local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local radius = MegaPopMath.FramingRadius(height, camera.FieldOfView, aspect)
	local degrees = if pops == 1 then settings.FirstDegrees else settings.Degrees
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		local elapsed = os.clock() - startTime
		if
			elapsed >= settings.Seconds
			or PopImpact.ReducedMotion()
			or not root.Parent
			or workspace.CurrentCamera ~= camera
			or camera.CameraType ~= Enum.CameraType.Scriptable
		then
			stop()
			return
		end
		local blend = MegaPopMath.CameraBlend(elapsed)
		local angle = baseAngle + math.rad(degrees) * blend
		local distance = flatRadius + (radius - flatRadius) * blend
		local lift = offset.Y + (height * settings.Lift - offset.Y) * blend
		local position = center
			+ Vector3.new(math.cos(angle) * distance, lift, math.sin(angle) * distance)
		local lookAt = center
		local rotation = start.Rotation:Lerp(CFrame.lookAt(position, lookAt).Rotation, blend)
		camera.CFrame = CFrame.new(position) * rotation
		camera.Focus = focus:Lerp(CFrame.new(lookAt), blend)
	end)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(stop)
	end
end

-- True while the swing owns the camera. MegaPop shakes on top of it instead of fighting it.
function PopCam.IsRunning(): boolean
	return restoreCamera ~= nil
end

function PopCam.Init()
	player.CharacterRemoving:Connect(stop)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return table.freeze(PopCam)
