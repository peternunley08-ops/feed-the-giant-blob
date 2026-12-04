--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AreaBannerMath = require(ReplicatedStorage.Shared.AreaBannerMath)
local Config = require(ReplicatedStorage.Shared.Config)
local MapRegionsMath = require(ReplicatedStorage.Shared.MapRegionsMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local UiStyle = require(script.Parent.UiStyle)

local player = Players.LocalPlayer
local cfg = Config.MapRegions
local timing = cfg.Banner
local currentBanner: Frame?
local lastShown: { [string]: number } = {}

local function label(parent: GuiObject, text: string, y: number, size: number)
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(8, y)
	line.Size = UDim2.new(1, -16, 0, size + 4)
	line.Text = text
	line.TextScaled = true
	line.Font = Enum.Font.FredokaOne
	line.TextColor3 = Color3.fromRGB(61, 36, 51)
	line.Parent = parent
end

local function showBanner(region: MapRegionsMath.Region)
	if currentBanner then
		currentBanner:Destroy()
	end

	local slot = Instance.new("Frame")
	slot.Name = "AreaBanner"
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = 0 -- first row, so chips never push it out of view
	slot.Size = UDim2.new(1, 0, 0, 76)

	local motion = Instance.new("CanvasGroup")
	motion.BackgroundTransparency = 1
	motion.Size = UDim2.fromScale(1, 1)
	motion.Parent = slot

	local card = Instance.new("Frame")
	card.Position = UDim2.fromOffset(4, 12)
	card.Size = UDim2.new(1, -8, 0, 52)
	UiStyle.Card(card)
	card.Parent = motion
	label(card, region.Name, 4, 22)
	label(card, region.Tagline, 28, 16)

	local reduced = PopImpact.ReducedMotion()
	local rest = UDim2.new()
	local raised = UDim2.fromOffset(0, -8)
	motion.Position = if reduced then rest else raised
	motion.GroupTransparency = if reduced then 1 else 0
	currentBanner = slot
	slot.Parent = PopupQueue.TopBanners()
	SoundFx.Play("Click", nil, timing.ChimeVolume) -- not the daily-reward sting

	task.spawn(function()
		local enter = TweenService:Create(
			motion,
			TweenInfo.new(
				timing.Enter,
				if reduced then Enum.EasingStyle.Quad else Enum.EasingStyle.Back,
				Enum.EasingDirection.Out
			),
			if reduced then { GroupTransparency = 0 } else { Position = rest }
		)
		enter:Play()
		task.wait(timing.Enter + timing.Hold)
		if currentBanner ~= slot then
			return
		end
		local exit = TweenService:Create(
			motion,
			TweenInfo.new(timing.Exit, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			if reduced
				then { GroupTransparency = 1 }
				else { Position = raised, GroupTransparency = 1 }
		)
		exit:Play()
		task.wait(timing.Exit)
		if currentBanner == slot then
			currentBanner = nil
			slot:Destroy()
		end
	end)
end

local character: Model?
local state: AreaBannerMath.State?
while true do
	local activeCharacter = player.Character
	local root = activeCharacter and activeCharacter:FindFirstChild("HumanoidRootPart")
	if character ~= activeCharacter or not root then
		character = activeCharacter
		state = nil
		if currentBanner then
			currentBanner:Destroy()
			currentBanner = nil
		end
	end
	if root and root:IsA("BasePart") then
		local region = MapRegionsMath.atPosition(root.Position)
		local changed
		state, changed = AreaBannerMath.step(state, region.Id, os.clock(), timing.Debounce)
		local now = os.clock()
		if changed and AreaBannerMath.due(lastShown, region.Id, now, timing.Cooldown) then
			lastShown[region.Id] = now
			showBanner(region)
		end
	end
	task.wait(timing.Poll)
end
