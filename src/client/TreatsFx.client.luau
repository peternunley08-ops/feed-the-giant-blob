--!strict
-- Village treats (issue #230): using a treat Tool lifts it toward the face, puffs steam or
-- crumbs and plays a pitched sound. Cosmetic and client only; the server hands out the Tools.
-- Only the local player's own held Tool animates. Others see the Tool in hand but not the lift.
-- shortcut: the Grip tween assumes the Tool is held upright; revisit if a treat gets another grip.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundFx = require(script.Parent.SoundFx)

if not Config.Season.Christmas then
	return -- no treat Tools exist outside the Christmas season
end

local settings = Config.Season.Treats
type Item = typeof(settings.Items[1])
local itemsByName: { [string]: Item } = {}
for _, item in settings.Items do
	itemsByName[item.Name] = item
end

local weak = { __mode = "k" }
local lastUsed: { [Tool]: number } = setmetatable({}, weak) :: any
local gripTween: { [Tool]: Tween } = setmetatable({}, weak) :: any
local connections: { [Tool]: { RBXScriptConnection } } = setmetatable({}, weak) :: any
local sipOut = TweenInfo.new(settings.SipSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local sipBack = TweenInfo.new(settings.SipSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.In)

local function isHeldByMe(tool: Tool): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and tool.Parent == character
end

-- Tweens the Grip and runs `onDone` only if it finished while I still hold the Tool.
local function tweenGrip(tool: Tool, info: TweenInfo, grip: CFrame, onDone: (() -> ())?)
	local previous = gripTween[tool]
	if previous then
		previous:Cancel()
	end
	local tween = TweenService:Create(tool, info, { Grip = grip })
	gripTween[tool] = tween
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and onDone and isHeldByMe(tool) then
			onDone()
		end
	end)
	tween:Play()
end

local function sip(tool: Tool, item: Item, rest: CFrame)
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	-- Turning the grip tips the Tool's top back toward the face.
	local lifted = rest * CFrame.Angles(-math.rad(settings.SipTiltDeg), 0, 0)
	tweenGrip(tool, sipOut, lifted, function()
		local burst = tool:FindFirstChild("Burst", true)
		if burst and burst:IsA("ParticleEmitter") then
			burst:Emit(item.FxCount)
		end
		SoundFx.Play(item.Sound, handle.Position, nil, item.Pitch)
		task.delay(settings.HoldSeconds, function()
			if isHeldByMe(tool) then
				tweenGrip(tool, sipBack, rest, nil)
			end
		end)
	end)
end

local function unwatch(tool: Instance)
	if not tool:IsA("Tool") then
		return
	end
	for _, connection in connections[tool] or {} do
		connection:Disconnect()
	end
	connections[tool] = nil
end

local function watch(tool: Instance)
	if not tool:IsA("Tool") or connections[tool] then
		return
	end
	local rest = tool.Grip -- recorded once, before any sip can move it
	connections[tool] = {
		tool.Activated:Connect(function()
			local item = itemsByName[tool.Name]
			local now = os.clock()
			if
				not item
				or not isHeldByMe(tool)
				or now - (lastUsed[tool] or -math.huge) < settings.ActivateCooldown
			then
				return
			end
			lastUsed[tool] = now
			sip(tool, item, rest)
		end),
		tool.Unequipped:Connect(function()
			local tween = gripTween[tool]
			if tween then
				tween:Cancel()
			end
			tool.Grip = rest
		end),
	}
end

CollectionService:GetInstanceAddedSignal(settings.Tag):Connect(watch)
CollectionService:GetInstanceRemovedSignal(settings.Tag):Connect(unwatch)
for _, tool in CollectionService:GetTagged(settings.Tag) do
	watch(tool)
end
