--!strict
-- POP Cam (Masterplan 5.6). When you POP a Gold (tier 4) or higher blob, the camera makes a
-- smooth 1.5 s swing around the confetti burst and lands back exactly where it started,
-- then hands control back to the normal Custom camera. Dying or respawning ends it at once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Hud = require(script.Parent.HudController)

local PopCam = {}

local player = Players.LocalPlayer
local MIN_TIER = 4
local SWING_SECONDS = 1.5
-- PopFx holds the camera through the Mega POP wind-up; swing from the burst.
local START_DELAY = Config.MegaPop.WindUpSeconds
local SWING_DEGREES = 70
local BIND_NAME = "PopCam"

local running = false

local function stop()
	if not running then
		return
	end
	running = false
	RunService:UnbindFromRenderStep(BIND_NAME)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function swing(center: Vector3, height: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if running or not camera or not root or not root:IsA("BasePart") then
		return
	end
	running = true
	local start = camera.CFrame
	local startTime = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable

	-- Orbit around the burst at the camera's current distance, keeping the player in frame.
	local flat = Vector3.new(1, 0, 1)
	local offset = (start.Position - center) * flat
	local radius = math.max(offset.Magnitude, height * 1.4, 24)
	local baseAngle = math.atan2(offset.Z, offset.X)
	local lift = math.max(start.Position.Y - center.Y, height * 0.4)

	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		local alpha = math.clamp((os.clock() - startTime) / SWING_SECONDS, 0, 1)
		if alpha >= 1 or not root.Parent then
			camera.CFrame = start
			stop()
			return
		end
		-- 0 -> 1 -> 0, so the swing ends where it began and the hand-back is seamless.
		local blend = math.sin(math.pi * alpha)
		local angle = baseAngle + math.rad(SWING_DEGREES) * blend
		local orbitPos = center
			+ Vector3.new(
				math.cos(angle) * radius,
				lift + height * 0.2 * blend,
				math.sin(angle) * radius
			)
		local lookAt = center:Lerp(root.Position, 0.35)
		local orbit = CFrame.lookAt(orbitPos, lookAt)
		camera.CFrame = start:Lerp(orbit, math.clamp(blend * 1.6, 0, 1))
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
	return running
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
		if not rose or typeof(poppedTier) ~= "number" or poppedTier < MIN_TIER then
			return
		end
		local body = Hud.FindBlob(player)
		if not body then
			return
		end
		local center, height = body.Position, body.Size.Y
		task.delay(START_DELAY, swing, center, height)
	end)

	player.CharacterRemoving:Connect(stop)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return table.freeze(PopCam)
