--!strict
-- POP Cam (Masterplan 5.6). When you POP a Gold (tier 4) or higher blob, the camera makes a
-- smooth 1.5 s swing around the confetti burst and lands back exactly where it started,
-- then hands control back to the normal Custom camera. Dying or respawning ends it at once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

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

local function swing(center: Vector3, size: Vector3, character: Model)
	if PopImpact.ReducedMotion() then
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
	local clearance = Vector2.new(size.X, size.Z).Magnitude / 2 + settings.Clearance
	if flatRadius < clearance then
		return
	end
	restoreCamera = function()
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
	local radius = math.max(flatRadius, size.Y * 1.4, settings.MinRadius)
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		local alpha = (os.clock() - startTime) / settings.Seconds
		if
			alpha >= 1
			or not root.Parent
			or workspace.CurrentCamera ~= camera
			or camera.CameraType ~= Enum.CameraType.Scriptable
		then
			stop()
			return
		end
		local blend = math.sin(math.pi * alpha)
		local angle = baseAngle + math.rad(settings.Degrees) * blend
		local distance = flatRadius + (radius - flatRadius) * blend
		local position = center
			+ Vector3.new(
				math.cos(angle) * distance,
				offset.Y + size.Y * 0.2 * blend,
				math.sin(angle) * distance
			)
		local lookAt = center:Lerp(root.Position, 0.35)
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
	-- Tier goes up when a blob POPs (and the server sets it just before Pops), so the tier
	-- being popped is the one from before that change. Rainbow stays Rainbow when popped.
	local tier = player:GetAttribute("Tier")
	local tierBefore = tier
	local tierChangedAt = -math.huge
	player:GetAttributeChangedSignal("Tier"):Connect(function()
		tierBefore = tier
		tier = player:GetAttribute("Tier")
		tierChangedAt = os.clock()
	end)
	local lastPops = player:GetAttribute("Pops")
	player:GetAttributeChangedSignal("Pops"):Connect(function()
		local pops = player:GetAttribute("Pops")
		local poppedTier = if os.clock() - tierChangedAt < 0.5 then tierBefore else tier
		local rose = typeof(pops) == "number" and typeof(lastPops) == "number" and pops > lastPops
		lastPops = pops
		if not rose or typeof(poppedTier) ~= "number" or poppedTier < settings.MinTier then
			return
		end
		local center = player:GetAttribute("LastPopCenter")
		local size = player:GetAttribute("LastPopSize")
		local character = player.Character
		if typeof(center) == "Vector3" and typeof(size) == "Vector3" and character then
			local hitStop = if Config.Dopamine.Enabled then Config.Dopamine.HitStop else 0
			task.delay(Config.MegaPop.WindUpSeconds + hitStop, swing, center, size, character)
		end
	end)

	player.CharacterRemoving:Connect(stop)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return table.freeze(PopCam)
