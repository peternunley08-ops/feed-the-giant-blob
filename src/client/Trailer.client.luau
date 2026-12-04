--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local settings = require(ReplicatedStorage.Shared.Config).Trailer
local player = Players.LocalPlayer
if not RunService:IsStudio() and player.UserId ~= settings.OwnerUserId then
	return
end

local playerGui = player:WaitForChild("PlayerGui")
local coreTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack }
local coreEnabled: { [Enum.CoreGuiType]: boolean } = {}
local screens: { [ScreenGui]: { Enabled: boolean, Connection: RBXScriptConnection } } = {}
local added: RBXScriptConnection? = nil

local function hideScreen(instance: Instance)
	if not added or not instance:IsA("ScreenGui") or screens[instance] then
		return
	end
	local enabled = instance.Enabled
	local connection = instance:GetPropertyChangedSignal("Enabled"):Connect(function()
		if added and instance:IsDescendantOf(playerGui) then
			instance.Enabled = false
		end
	end)
	screens[instance] = { Enabled = enabled, Connection = connection }
	instance.Enabled = false
end

local function toggleCapture()
	if added then
		added:Disconnect()
		added = nil
		for screen, original in screens do
			original.Connection:Disconnect()
			screen.Enabled = original.Enabled
		end
		table.clear(screens)
		for coreType, enabled in coreEnabled do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, coreType, enabled)
		end
		table.clear(coreEnabled)
		return
	end

	added = playerGui.DescendantAdded:Connect(hideScreen)
	for _, instance in playerGui:GetDescendants() do
		hideScreen(instance)
	end
	for _, coreType in coreTypes do
		pcall(function()
			coreEnabled[coreType] = StarterGui:GetCoreGuiEnabled(coreType)
			StarterGui:SetCoreGuiEnabled(coreType, false)
		end)
	end
end

local bindName = "TrailerCamera"
local camera: Camera? = nil
local originalFov = 0
local shot = settings.Shots[Enum.KeyCode.KeypadOne]
local pulseEnds = 0
local lastPops = player:GetAttribute("Pops")
player:GetAttributeChangedSignal("Pops"):Connect(function()
	local pops = player:GetAttribute("Pops")
	if camera and typeof(lastPops) == "number" and typeof(pops) == "number" and pops > lastPops then
		pulseEnds = os.clock() + settings.PopPulseSeconds
	end
	lastPops = pops
end)

local function stopCamera()
	local current = camera
	if not current then
		return
	end
	camera = nil
	RunService:UnbindFromRenderStep(bindName)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		current.CameraSubject = humanoid
	end
	current.FieldOfView = originalFov
	current.CameraType = Enum.CameraType.Custom
end

local function toggleCamera()
	if camera then
		stopCamera()
		return
	end
	local current = workspace.CurrentCamera
	if not current or current.CameraType ~= Enum.CameraType.Custom then
		return
	end

	camera = current
	originalFov = current.FieldOfView
	pulseEnds = 0
	shot = settings.Shots[Enum.KeyCode.KeypadOne]
	current.CameraType = Enum.CameraType.Scriptable
	local frame = current.CFrame
	local focus = current.Focus
	RunService:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value, function(dt)
		if workspace.CurrentCamera ~= current then
			stopCamera()
			return
		end
		local alpha = 1 - math.exp(-settings.Smoothing * math.min(dt, settings.MaxDeltaTime))
		local target = settings.PlazaCenter + shot.LookAt
		frame = frame:Lerp(CFrame.lookAt(settings.PlazaCenter + shot.Position, target), alpha)
		focus = focus:Lerp(CFrame.new(target), alpha)
		current.CFrame = frame
		current.Focus = focus

		local pulse = math.clamp((pulseEnds - os.clock()) / settings.PopPulseSeconds, 0, 1)
		local targetFov = shot.Fov + settings.PopFovBoost * pulse
		current.FieldOfView += (targetFov - current.FieldOfView) * alpha
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F8 then
		toggleCapture()
	elseif input.KeyCode == Enum.KeyCode.F7 then -- F9 is Roblox's dev console
		toggleCamera()
	elseif camera then
		shot = settings.Shots[input.KeyCode] or shot
	end
end)
