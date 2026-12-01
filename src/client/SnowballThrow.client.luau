--!strict
-- Throwing a Snowball (issue #222). Using the Tool sends only where to aim: the mouse, or the
-- camera's look on touch screens. The server checks it and flies the snowball; nothing here
-- decides a hit. The server tells every client where a snowball landed, and each client draws
-- the white puff itself from one reusable emitter. The Tool only exists in the Christmas season,
-- so this does nothing otherwise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnowballMath = require(ReplicatedStorage.Shared.SnowballMath)
local SoundFx = require(script.Parent.SoundFx)

local settings = Config.Season.Snowballs
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local throwRemote = remotes:WaitForChild(RemoteNames.SnowballThrow) :: RemoteEvent
local impactRemote = remotes:WaitForChild(RemoteNames.SnowballImpact) :: RemoteEvent
local PUFF_TEXTURE = "rbxasset://textures/particles/smoke_main.dds" -- built into the engine

local lastThrow: number? = nil

-- One invisible anchored part holds a small ring of emitters; each impact uses the next one,
-- so two hits in the same frame each get their own puff.
local puffAnchor = Instance.new("Part")
puffAnchor.Name = "SnowballPuff"
puffAnchor.Anchored = true
puffAnchor.CanCollide = false
puffAnchor.CanQuery = false
puffAnchor.CanTouch = false
puffAnchor.Transparency = 1
puffAnchor.Size = Vector3.one
puffAnchor.CFrame = CFrame.identity
local puffs: { { attachment: Attachment, emitter: ParticleEmitter } } = {}
for i = 1, settings.PuffPool do
	local attachment = Instance.new("Attachment")
	attachment.Name = "Puff" .. i
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = PUFF_TEXTURE
	puff.Rate = 0
	puff.Lifetime = NumberRange.new(settings.PuffSeconds)
	puff.Speed = NumberRange.new(settings.PuffSpeed)
	puff.SpreadAngle = Vector2.new(180, 180)
	puff.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, settings.PuffSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	puff.LightEmission = 0.3
	puff.Parent = attachment
	attachment.Parent = puffAnchor
	table.insert(puffs, { attachment = attachment, emitter = puff })
end
puffAnchor.Parent = workspace
local nextPuff = 1

impactRemote.OnClientEvent:Connect(function(at: unknown)
	if not SnowballMath.isFiniteVector(at) then
		return
	end
	local hit = at :: Vector3
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - hit).Magnitude > settings.PuffCullDistance then
		return
	end
	local slot = puffs[nextPuff]
	nextPuff = nextPuff % #puffs + 1
	slot.attachment.WorldPosition = hit
	slot.emitter:Emit(settings.PuffCount)
end)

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
	local now = os.clock()
	if not SnowballMath.canAct(lastThrow, now, settings.ThrowCooldownSeconds) then
		return
	end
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
	lastThrow = now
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
