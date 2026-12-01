--!strict
-- Village treats (issue #230): using a treat Tool lifts it toward the face, puffs steam or
-- crumbs and plays a pitched sound. Cosmetic and client only; the server hands out the Tools.
-- Others see the Tool in hand but not the lift or the puff.
-- shortcut: the Grip tween assumes the Tool is held upright; revisit if a treat gets another grip.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundFx = require(script.Parent.SoundFx)

if not Config.Season.Christmas then
	return -- no treat Tools exist outside the Christmas season
end

local settings = Config.Season.Treats
local sounds = (Config.Sounds :: any) :: { [string]: { Id: number, Volume: number } }
local itemsByName: { [string]: typeof(settings.Items[1]) } = {}
for _, item in settings.Items do
	itemsByName[item.Name] = item
end

local lastUsed: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any
local sipOut = TweenInfo.new(settings.SipSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local sipBack = TweenInfo.new(settings.SipSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.In)

local function playSound(handle: BasePart, item: typeof(settings.Items[1]))
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. sounds[item.Sound].Id
	sound.Volume = sounds[item.Sound].Volume
	sound.PlaybackSpeed = item.Pitch
	sound.SoundGroup = SoundFx.SfxGroup()
	sound.Parent = handle
	sound:Play()
	Debris:AddItem(sound, settings.SoundDespawnSeconds)
end

local function sip(tool: Tool, item: typeof(settings.Items[1]))
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local rest = tool.Grip
	-- Turning the grip tips the Tool's top back toward the face.
	local lifted = rest * CFrame.Angles(-math.rad(settings.SipTiltDeg), 0, 0)
	local up = TweenService:Create(tool, sipOut, { Grip = lifted })
	up.Completed:Once(function()
		local burst = tool:FindFirstChild("Burst", true)
		if burst and burst:IsA("ParticleEmitter") then
			burst:Emit(item.Fx.Count)
		end
		playSound(handle, item)
		task.delay(settings.HoldSeconds, function()
			local down = TweenService:Create(tool, sipBack, { Grip = rest })
			down.Completed:Once(function()
				tool.Grip = rest
			end)
			down:Play()
		end)
	end)
	up:Play()
end

local function watch(tool: Instance)
	if not tool:IsA("Tool") then
		return
	end
	tool.Activated:Connect(function()
		local item = itemsByName[tool.Name]
		local now = os.clock()
		if not item or now - (lastUsed[tool] or -math.huge) < settings.ActivateCooldown then
			return
		end
		lastUsed[tool] = now
		sip(tool, item)
	end)
end

CollectionService:GetInstanceAddedSignal(settings.Tag):Connect(watch)
for _, tool in CollectionService:GetTagged(settings.Tag) do
	watch(tool)
end
