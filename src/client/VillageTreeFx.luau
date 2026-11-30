--!strict
-- Village tree meter UI, light show, and toast (issue #134). Cosmetic only.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)

local STAR_TAG = "VillageTreeStar"
local BULB_TAG = "VillageTreeBulb"
local FLASH_SECONDS = 1.4
local WAIT_SECONDS = 20

local VillageTreeFx = {}

local function makeToast(stack: Frame, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 40)
	label.BackgroundColor3 = Color3.fromRGB(40, 75, 52)
	label.BackgroundTransparency = 0.1
	label.TextColor3 = Color3.fromRGB(255, 245, 210)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextWrapped = true
	label.Active = false
	label.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(380, 56)
	limit.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = label
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	label.Parent = stack
	return label
end

local function waitForTaggedStar(root: Instance, component: string): BasePart?
	local deadline = os.clock() + WAIT_SECONDS
	while os.clock() < deadline do
		for _, inst in CollectionService:GetTagged(STAR_TAG) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(root) then
				return inst
			end
		end
		local added = CollectionService:GetInstanceAddedSignal(STAR_TAG):Wait()
		if added:IsA("BasePart") and added:IsDescendantOf(root) then
			return added
		end
	end
	warn(("[%s] Timed out waiting for %s under %s"):format(component, STAR_TAG, root:GetFullName()))
	return nil
end

function VillageTreeFx.Init(_playerGui: PlayerGui): () -> ()
	local season = Config.Season
	if not season.Christmas then
		return function() end
	end

	local tree = season.Village.Tree
	local progressAttr = tree.ProgressAttribute
	local targetAttr = tree.TargetAttribute
	local litAttr = tree.LitAttribute
	local destroyed = false
	local connections: { RBXScriptConnection } = {}

	local decor = Startup.Wait(workspace, "BlobmasDecor", "VillageTreeFx")
	if not decor or destroyed then
		return function() end
	end

	local village = Startup.Wait(decor, "BlobmasVillage", "VillageTreeFx")
	if not village or destroyed then
		return function() end
	end

	local star = waitForTaggedStar(village, "VillageTreeFx")
	if not star or destroyed then
		return function() end
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "VillageTreeMeter"
	billboard.Adornee = star
	billboard.Size = UDim2.fromOffset(120, 36)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 140
	billboard.AlwaysOnTop = true
	billboard.Parent = star

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(28, 42, 34)
	frame.BorderSizePixel = 0
	frame.Parent = billboard
	local frameCorner = Instance.new("UICorner")
	frameCorner.CornerRadius = UDim.new(0, 8)
	frameCorner.Parent = frame

	local starIcon = Instance.new("TextLabel")
	starIcon.Size = UDim2.fromOffset(28, 28)
	starIcon.Position = UDim2.fromOffset(4, 4)
	starIcon.BackgroundTransparency = 1
	starIcon.Text = "★"
	starIcon.Font = Enum.Font.FredokaOne
	starIcon.TextSize = 22
	starIcon.TextColor3 = Color3.fromRGB(255, 210, 80)
	starIcon.Parent = frame

	local barBack = Instance.new("Frame")
	barBack.Position = UDim2.fromOffset(34, 12)
	barBack.Size = UDim2.new(1, -40, 0, 12)
	barBack.BackgroundColor3 = Color3.fromRGB(18, 28, 22)
	barBack.BorderSizePixel = 0
	barBack.Parent = frame
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 6)
	barCorner.Parent = barBack

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(120, 210, 140)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = barFill

	local burst = Instance.new("ParticleEmitter")
	burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	burst.Rate = 0
	burst.Lifetime = NumberRange.new(0.6, 1.1)
	burst.Speed = NumberRange.new(6, 14)
	burst.SpreadAngle = Vector2.new(360, 360)
	burst.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120))
	burst.LightEmission = 0.8
	burst.Size = NumberSequence.new(0.6)
	burst.Parent = star

	local toast = makeToast(PopupQueue.TopBanners(), 22)
	local toastUntil = 0
	local flashUntil = 0
	local bulbDefaults: { [BasePart]: number } = {}

	local function bindStar(nextStar: BasePart)
		star = nextStar
		billboard.Adornee = nextStar
		billboard.Parent = nextStar
		burst.Parent = nextStar
	end

	local function restoreBulbs()
		for part, default in bulbDefaults do
			if part.Parent then
				part.Transparency = default
			end
		end
		table.clear(bulbDefaults)
	end

	local function beginFlash()
		restoreBulbs()
		for _, inst in CollectionService:GetTagged(BULB_TAG) do
			if inst:IsA("BasePart") and village:IsAncestorOf(inst) then
				bulbDefaults[inst] = inst.Transparency
				inst.Transparency = 0.15
			end
		end
	end

	local function refreshMeter()
		local target = workspace:GetAttribute(targetAttr)
		local prog = workspace:GetAttribute(progressAttr)
		if typeof(target) ~= "number" or target <= 0 or typeof(prog) ~= "number" then
			return
		end
		local ratio = math.clamp(prog / target, 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end

	local lastLit = workspace:GetAttribute(litAttr)
	if typeof(lastLit) ~= "number" then
		lastLit = 0
	end

	local function onLit()
		local treeCfg = season.Village.Tree
		toast.Text = ("The tree is lit! Everyone gets +%d%% growth for %ds"):format(
			math.round((treeCfg.BoostMultiplier - 1) * 100),
			treeCfg.BoostSeconds
		)
		toastUntil = workspace:GetServerTimeNow() + Config.WeatherPartyToastSeconds
		toast.Visible = true
		burst:Emit(80)
		SoundFx.Play("TreeLit", star.Position)
		flashUntil = workspace:GetServerTimeNow() + FLASH_SECONDS
		beginFlash()
	end

	table.insert(
		connections,
		workspace:GetAttributeChangedSignal(progressAttr):Connect(refreshMeter)
	)
	table.insert(connections, workspace:GetAttributeChangedSignal(targetAttr):Connect(refreshMeter))
	table.insert(
		connections,
		workspace:GetAttributeChangedSignal(litAttr):Connect(function()
			local id = workspace:GetAttribute(litAttr)
			if typeof(id) == "number" and id > lastLit then
				lastLit = id
				onLit()
			end
		end)
	)
	table.insert(
		connections,
		CollectionService:GetInstanceAddedSignal(STAR_TAG):Connect(function(inst)
			if destroyed or not inst:IsA("BasePart") or not village:IsAncestorOf(inst) then
				return
			end
			bindStar(inst)
		end)
	)
	refreshMeter()

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			local t = workspace:GetServerTimeNow()
			if toast.Visible and t >= toastUntil then
				toast.Visible = false
			end
			if t >= flashUntil and next(bulbDefaults) ~= nil then
				restoreBulbs()
			end
			local flashing = t < flashUntil
			if flashing then
				starIcon.TextColor3 = Color3.fromRGB(255, 245, 170)
			else
				starIcon.TextColor3 = Color3.fromRGB(255, 210, 80)
			end
		end)
	)

	return function()
		destroyed = true
		restoreBulbs()
		for _, connection in connections do
			connection:Disconnect()
		end
		billboard:Destroy()
		burst:Destroy()
		toast:Destroy()
	end
end

return table.freeze(VillageTreeFx)
