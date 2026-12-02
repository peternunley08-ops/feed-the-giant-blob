--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopupQueue = require(script.Parent.PopupQueue)

local NibbletFx = {}

local function label(parent: Instance): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundColor3 = Color3.fromRGB(71, 49, 104)
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = Color3.fromRGB(30, 24, 56)
	text.TextStrokeTransparency = 0.35
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Active = false
	local corner = Instance.new("UICorner")
	corner.Parent = text
	text.Parent = parent
	return text
end

function NibbletFx.Init(lifetime: Instance)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local wardrobeGui: ScreenGui? = nil
	local wardrobeToggle: GuiButton? = nil
	local function bindWardrobe(child: Instance)
		if child.Name ~= "Wardrobe" or not child:IsA("ScreenGui") then
			return
		end
		wardrobeGui = child
		local toggle = playerGui:FindFirstChild("WardrobeToggle", true)
		wardrobeToggle = if toggle and toggle:IsA("GuiButton") then toggle else nil
	end
	for _, child in playerGui:GetChildren() do
		bindWardrobe(child)
	end
	playerGui.ChildAdded:Connect(bindWardrobe)
	playerGui.ChildRemoved:Connect(function(child)
		if child == wardrobeGui then
			wardrobeGui = nil
			wardrobeToggle = nil
		end
	end)
	local screen = Instance.new("ScreenGui")
	screen.Name = "NibbletAlerts"
	screen.DisplayOrder = 6
	screen.ResetOnSpawn = false
	screen.Parent = playerGui

	local banner = label(PopupQueue.TopBanners())
	banner.LayoutOrder = 35
	banner.Size = UDim2.new(1, 0, 0, 34)
	banner.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(336, 34)
	limit.Parent = banner
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = banner
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 15
	textLimit.Parent = banner
	local bannerId = 0
	local function show(message: string, seconds: number)
		bannerId += 1
		local id = bannerId
		banner.Text = message
		banner.Visible = true
		task.delay(seconds, function()
			if screen.Parent and id == bannerId then
				banner.Visible = false
			end
		end)
	end

	local tracked: { [Instance]: () -> () } = {}
	local function untrack(instance: Instance)
		local cleanup = tracked[instance]
		if cleanup then
			tracked[instance] = nil
			cleanup()
		end
	end

	local function track(instance: Instance)
		if tracked[instance] or not instance:IsA("Model") then
			return
		end

		local connections: { RBXScriptConnection } = {}
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "NibbletStatus"
		billboard.AlwaysOnTop = true
		billboard.ResetOnSpawn = false
		billboard.Size = UDim2.fromOffset(176, 46)
		billboard.StudsOffsetWorldSpace = Vector3.yAxis * 3.5
		billboard.MaxDistance = Config.FeedRange + 15
		billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		billboard.Parent = screen

		local trackBar = Instance.new("Frame")
		trackBar.Size = UDim2.fromScale(1, 1)
		trackBar.BackgroundColor3 = Color3.fromRGB(71, 49, 104)
		trackBar.BorderSizePixel = 0
		trackBar.Parent = billboard
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = Color3.fromRGB(245, 187, 121)
		fill.BorderSizePixel = 0
		fill.Position = UDim2.fromScale(0, 0.86)
		fill.ZIndex = 1
		fill.Parent = trackBar
		local status = label(trackBar)
		status.BackgroundTransparency = 1
		status.Size = UDim2.fromScale(1, 0.85)
		status.ZIndex = 2

		local alerted = false
		local sparkled = false
		local lastHits = 0
		local sparkle: ParticleEmitter? = nil
		local function ensureSparkle(body: BasePart): ParticleEmitter
			if sparkle and sparkle.Parent == body then
				return sparkle
			end
			if sparkle then
				sparkle:Destroy()
			end
			local burst = Instance.new("ParticleEmitter")
			burst.Enabled = false
			burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			burst.Color =
				ColorSequence.new(Color3.fromRGB(255, 218, 125), Color3.fromRGB(211, 163, 255))
			burst.Lifetime = NumberRange.new(0.35, 0.7)
			burst.Speed = NumberRange.new(4, 8)
			burst.SpreadAngle = Vector2.new(180, 180)
			burst.Parent = body
			sparkle = burst
			return burst
		end
		local function update()
			local body = instance:FindFirstChild("Body")
			if not body or not body:IsA("BasePart") then
				return
			end
			billboard.Adornee = body
			local state = instance:GetAttribute("State")
			local rawHits = instance:GetAttribute("Hits")
			local hits = if typeof(rawHits) == "number" then rawHits else 0
			local maximum = instance:GetAttribute("MaxHits") or Config.NibbletHitsToShoo
			local progress = instance:GetAttribute("Progress")
			fill.Size = UDim2.fromScale(if typeof(progress) == "number" then progress else 0, 0.14)
			fill.Visible = state == "Walking"
			if hits > lastHits and state ~= "Shooed" then
				ensureSparkle(body):Emit(8)
			end
			lastHits = hits
			if state == "Shooed" then
				status.Text = "Hee hee!"
				if not sparkled then
					sparkled = true
					ensureSparkle(body):Emit(24)
				end
			else
				local message = if state == "Nibbling" then "Nibbling! (1/2 speed)" else "Yum!"
				status.Text = string.format("%s\n%s/%s", message, tostring(hits), tostring(maximum))
			end
			if
				not alerted
				and state == "Walking"
				and instance:GetAttribute("OwnerUserId") == player.UserId
			then
				alerted = true
				show(
					string.format("Nibblet! Get close and hit it %dx!", Config.NibbletHitsToShoo),
					Config.NibbletAlertSeconds
				)
			end
		end

		tracked[instance] = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			billboard:Destroy()
			if sparkle then
				sparkle:Destroy()
			end
		end
		table.insert(
			connections,
			instance.Destroying:Connect(function()
				untrack(instance)
			end)
		)
		table.insert(connections, instance.ChildAdded:Connect(update))
		table.insert(
			connections,
			RunService.RenderStepped:Connect(function()
				local camera = workspace.CurrentCamera
				local body = billboard.Adornee
				if not wardrobeToggle and wardrobeGui then
					-- The toggle is built after the Wardrobe gui is parented and then docks on the HUD
					-- rail, so find it lazily anywhere in PlayerGui.
					local found = playerGui:FindFirstChild("WardrobeToggle", true)
					wardrobeToggle = if found and found:IsA("GuiButton") then found else nil
				end
				local toggle = wardrobeToggle
				if
					not camera
					or not body
					or not body:IsA("BasePart")
					or not wardrobeGui
					or not wardrobeGui.Enabled
					or not toggle
					or not toggle.Visible
				then
					billboard.Enabled = true
					return
				end
				local center =
					camera:WorldToScreenPoint(body.Position + billboard.StudsOffsetWorldSpace)
				local halfWidth, halfHeight =
					billboard.Size.X.Offset / 2, billboard.Size.Y.Offset / 2
				local topLeft = toggle.AbsolutePosition
				local bottomRight = topLeft + toggle.AbsoluteSize
				local overlaps = center.Z > 0
					and center.X + halfWidth >= topLeft.X
					and center.X - halfWidth <= bottomRight.X
					and center.Y + halfHeight >= topLeft.Y
					and center.Y - halfHeight <= bottomRight.Y
				billboard.Enabled = not overlaps
			end)
		)
		for _, attribute in { "OwnerUserId", "State", "Hits", "MaxHits", "Progress" } do
			table.insert(connections, instance:GetAttributeChangedSignal(attribute):Connect(update))
		end
		update()
	end

	local initialShooId = player:GetAttribute("NibbletShooId")
	local lastShooId = if typeof(initialShooId) == "number" then initialShooId else 0
	local connections = {
		CollectionService:GetInstanceAddedSignal("Nibblet"):Connect(track),
		CollectionService:GetInstanceRemovedSignal("Nibblet"):Connect(untrack),
		player:GetAttributeChangedSignal("NibbletShooId"):Connect(function()
			local shooId = player:GetAttribute("NibbletShooId")
			if typeof(shooId) ~= "number" or shooId <= lastShooId then
				return
			end
			lastShooId = shooId
			task.defer(function()
				if not screen.Parent or shooId ~= player:GetAttribute("NibbletShooId") then
					return
				end
				local coins = player:GetAttribute("NibbletCrumbCoins")
				if typeof(coins) == "number" then
					show(
						string.format("Nibblet shooed! +%d Crumb Bag!", coins),
						Config.NibbletRewardBannerSeconds
					)
				end
			end)
		end),
	}
	for _, instance in CollectionService:GetTagged("Nibblet") do
		track(instance)
	end
	lifetime.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		for instance in tracked do
			untrack(instance)
		end
		banner:Destroy()
		screen:Destroy()
	end)
end

return table.freeze(NibbletFx)
