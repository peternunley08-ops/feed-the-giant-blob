--!strict
-- Throwing a Snowball (issue #222). Using the Tool sends only where to aim: the mouse, or the
-- camera's look on touch screens. The server checks it and flies the snowball; nothing here
-- decides a hit. The Tool only exists in the Christmas season, so this does nothing otherwise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnowballMath = require(ReplicatedStorage.Shared.SnowballMath)
local SoundFx = require(script.Parent.SoundFx)

local settings = Config.Season.Snowballs
local player = Players.LocalPlayer
local throwRemote = ReplicatedStorage:WaitForChild("Remotes")
	:WaitForChild(RemoteNames.SnowballThrow) :: RemoteEvent

local function aimPoint(character: Model): Vector3
	local camera = workspace.CurrentCamera
	if camera and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local look = camera.CFrame.LookVector * settings.MaxAimDistance
		local hit = workspace:Raycast(camera.CFrame.Position, look, params)
		return if hit then hit.Position else camera.CFrame.Position + look
	end
	return player:GetMouse().Hit.Position
end

local function throw()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local aim = SnowballMath.clampAim(
		root.Position,
		aimPoint(character),
		settings.MaxAimDistance - settings.AimMarginStuds
	)
	throwRemote:FireServer(aim)
	SoundFx.Play("Throw", nil, nil, settings.ThrowSoundSpeed)
end

-- A Tool only sits in the character while it is held, so hook it when it appears there.
local function hook(child: Instance)
	if not child:IsA("Tool") or child.Name ~= settings.ToolName then
		return
	end
	local activated = child.Activated:Connect(throw)
	child.Unequipped:Once(function()
		activated:Disconnect()
	end)
end

local function watch(character: Model)
	character.ChildAdded:Connect(hook)
	for _, child in character:GetChildren() do
		hook(child)
	end
end

player.CharacterAdded:Connect(watch)
if player.Character then
	watch(player.Character)
end
