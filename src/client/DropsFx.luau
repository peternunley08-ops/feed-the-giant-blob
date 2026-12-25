--!strict
--[[
DropsFx: draws Surprise drops (issue #78). The server owns each drop as an invisible hitbox
tagged "SurpriseDrop"; this module only draws it: a parachute (or a falling-star trail for the
Golden Snack), a landing bounce, a bob and sparkle, a blink before it goes, a pickup pop and
floating reward text. Tapping the "Grab!" button asks the server; the server decides.
It also shows the free drop odds in a small info panel.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local DropMath = require(ReplicatedStorage.Shared.DropMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local BoostsChip = require(script.Parent.BoostsChip)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

type Visual = {
	id: number,
	kind: string,
	ownerId: number,
	position: Vector3,
	hitbox: BasePart,
	billboard: BillboardGui,
	landsAt: number,
	expiresAt: number,
	model: Model,
	body: { BasePart },
	canopy: { BasePart },
	label: TextLabel,
	button: TextButton,
	landed: boolean,
}

local TAG = "SurpriseDrop"
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local BOUNCE_SECONDS = 0.6
local CANOPY_FADE_SECONDS = 0.4
local GRAB_GRACE_SECONDS = 0.25
local TAG_DISTANCE = 140 -- studs from the camera; farther drops hide their tag and lie still
local GOLD = Color3.fromRGB(255, 204, 62)
local INK = Color3.fromRGB(56, 44, 87)
local KIND_COLORS: { [string]: Color3 } = {
	SnackPile = Color3.fromRGB(255, 150, 90),
	CoinBag = GOLD,
	GiftBox = Color3.fromRGB(255, 92, 150),
	GoldenSnack = GOLD,
}
local KIND_ICONS: { [string]: string } = {
	SnackPile = "🍪",
	CoinBag = "💰",
	GiftBox = "🎁",
	GoldenSnack = "🌟",
}

local settings = Config.SurpriseDrops
local player = Players.LocalPlayer
local DropsFx = {}
local visuals: { [Instance]: Visual } = {}
local popped: { [number]: boolean } = {}
local friendOf: { [number]: boolean } = {}
local grabRemote: RemoteEvent? = nil
local requestGrab: (Visual) -> () = function() end

local function piece(
	model: Model,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	-- Queryable so a click on the drop itself lands on it (ThrowController -> TryGrab).
	part.CanQuery = true
	part.CastShadow = false
	part.Parent = model
	return part
end

local function line(model: Model, from: Vector3, to: Vector3): Part
	return piece(
		model,
		Enum.PartType.Block,
		Vector3.new(0.08, 0.08, (to - from).Magnitude),
		CFrame.lookAt((from + to) / 2, to),
		Color3.new(1, 1, 1)
	)
end

local function buildGolden(model: Model): { BasePart }
	local core = piece(
		model,
		Enum.PartType.Ball,
		Vector3.new(2, 2, 2),
		CFrame.new(),
		GOLD,
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 12
	light.Brightness = 2
	light.Parent = core
	-- A falling-star trail behind the Golden Snack.
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 0.6, 0), Vector3.new(0, -0.6, 0)
	top.Parent, bottom.Parent = core, core
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color = ColorSequence.new(GOLD, Color3.new(1, 1, 1))
	trail.LightEmission = 1
	trail.Lifetime = 0.5
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = core
	return { core }
end

local function buildBody(model: Model, kind: string): { BasePart }
	local ball, block = Enum.PartType.Ball, Enum.PartType.Block
	local color = KIND_COLORS[kind] or GOLD
	if kind == "SnackPile" then
		return {
			piece(model, ball, Vector3.new(2.8, 1.3, 2.8), CFrame.new(0, -0.5, 0), color),
			piece(
				model,
				ball,
				Vector3.new(2.1, 1.1, 2.1),
				CFrame.new(0, 0.3, 0),
				Color3.fromRGB(255, 186, 214)
			),
			piece(
				model,
				ball,
				Vector3.new(0.7, 0.7, 0.7),
				CFrame.new(0, 1.05, 0),
				Color3.fromRGB(235, 50, 70)
			),
		}
	elseif kind == "CoinBag" then
		return {
			piece(
				model,
				ball,
				Vector3.new(2.6, 2.6, 2.6),
				CFrame.new(0, -0.2, 0),
				Color3.fromRGB(196, 140, 84)
			),
			piece(
				model,
				ball,
				Vector3.new(1, 0.6, 1),
				CFrame.new(0, 1.1, 0),
				Color3.fromRGB(150, 100, 60)
			),
			piece(
				model,
				Enum.PartType.Cylinder,
				Vector3.new(0.25, 1.3, 1.3),
				CFrame.new(0, -0.1, -1.25) * CFrame.Angles(0, math.rad(90), 0),
				color,
				Enum.Material.Neon
			),
		}
	elseif kind == "GiftBox" then
		local lid = Color3.fromRGB(255, 140, 185)
		return {
			piece(model, block, Vector3.new(2.4, 2, 2.4), CFrame.new(0, -0.3, 0), color),
			piece(model, block, Vector3.new(2.7, 0.55, 2.7), CFrame.new(0, 0.9, 0), lid),
			piece(model, block, Vector3.new(0.45, 2.7, 2.75), CFrame.new(0, 0.1, 0), GOLD),
			piece(model, block, Vector3.new(2.75, 2.7, 0.45), CFrame.new(0, 0.1, 0), GOLD),
			piece(model, ball, Vector3.new(0.9, 0.7, 0.9), CFrame.new(-0.4, 1.4, 0), GOLD),
			piece(model, ball, Vector3.new(0.9, 0.7, 0.9), CFrame.new(0.4, 1.4, 0), GOLD),
		}
	end
	return buildGolden(model)
end

local function buildCanopy(model: Model, kind: string): { BasePart }
	if kind == "GoldenSnack" then
		return {}
	end
	local canopy: { BasePart } = {
		piece(
			model,
			Enum.PartType.Ball,
			Vector3.new(6, 2.4, 6),
			CFrame.new(0, 5.4, 0),
			KIND_COLORS[kind] or GOLD
		),
	}
	for _, corner in
		{ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }
	do
		local top = Vector3.new(corner.X * 2.2, 4.6, corner.Y * 2.2)
		local bottom = Vector3.new(corner.X * 0.7, 0.9, corner.Y * 0.7)
		table.insert(canopy, line(model, top, bottom))
	end
	-- The canopy fades out but stays in the world. Leave it unclickable so a feed
	-- ray does not hit an invisible parachute and skip the throw.
	for _, part in canopy do
		part.CanQuery = false
	end
	return canopy
end

local function addSparkles(part: BasePart)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = SPARKLE_TEXTURE
	sparkles.LightEmission = 1
	sparkles.Rate = 8
	sparkles.Lifetime = NumberRange.new(0.6, 1.1)
	sparkles.Speed = NumberRange.new(1, 2.5)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Size = NumberSequence.new(0.5, 0)
	sparkles.Color = ColorSequence.new(GOLD)
	sparkles.Parent = part
end

local function canGrab(ownerId: number): boolean
	return ownerId == player.UserId or friendOf[ownerId] == true
end

-- Friends may grab your drops, so their "Grab!" button shows too (the server still checks).
local function checkFriend(visual: Visual)
	local ownerId = visual.ownerId
	if ownerId == player.UserId or friendOf[ownerId] ~= nil then
		return
	end
	task.spawn(function()
		local ok, result = pcall(player.IsFriendsWith, player, ownerId)
		friendOf[ownerId] = ok and result == true
		visual.button.Visible = canGrab(ownerId)
	end)
end

local function buildTag(visual: Visual)
	local gui = visual.billboard
	gui.Name = "DropTag"
	gui.Adornee = visual.hitbox
	gui.Enabled = visual.landed
	gui.Size = UDim2.fromOffset(120, 72)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = TAG_DISTANCE
	gui.Active = true
	gui.ResetOnSpawn = false
	local title = visual.label
	title.Size = UDim2.new(1, 0, 0, 24)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeColor3 = INK
	title.TextStrokeTransparency = 0.2
	title.Text = (KIND_ICONS[visual.kind] or "") .. " " .. DropMath.KindName(visual.kind)
	title.Parent = gui
	local grab = visual.button
	grab.AnchorPoint = Vector2.new(0.5, 0)
	grab.Position = UDim2.new(0.5, 0, 0, 28)
	grab.Size = UDim2.fromOffset(84, 44)
	grab.BackgroundColor3 = GOLD
	grab.TextColor3 = INK
	grab.Font = Enum.Font.GothamBlack
	grab.TextScaled = true
	grab.Text = "Grab!"
	grab.Visible = canGrab(visual.ownerId)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = grab
	grab.Activated:Connect(function()
		requestGrab(visual)
	end)
	grab.Parent = gui
	gui.Parent = player:FindFirstChildOfClass("PlayerGui")
	visual.model.Destroying:Connect(function()
		gui:Destroy()
	end)
end

local function addVisual(hitbox: Instance)
	if not hitbox:IsA("BasePart") or visuals[hitbox] then
		return
	end
	local id, kind = hitbox:GetAttribute("DropId"), hitbox:GetAttribute("Kind")
	local ownerId = hitbox:GetAttribute("OwnerUserId")
	local landsAt, expiresAt = hitbox:GetAttribute("LandsAt"), hitbox:GetAttribute("ExpiresAt")
	if
		typeof(id) ~= "number"
		or typeof(kind) ~= "string"
		or not DropMath.IsKind(kind)
		or typeof(ownerId) ~= "number"
		or typeof(landsAt) ~= "number"
		or typeof(expiresAt) ~= "number"
	then
		return
	end
	local model = Instance.new("Model")
	model.Name = "SurpriseDropFx"
	local body = buildBody(model, kind)
	addSparkles(body[1])
	local visual: Visual = {
		id = id,
		kind = kind,
		ownerId = ownerId,
		-- The hitbox centre sits HitboxSize/2 above the pad; the art rests 1.4 above it.
		position = hitbox.Position - Vector3.yAxis * (settings.HitboxSize / 2 - 1.4),
		hitbox = hitbox,
		billboard = Instance.new("BillboardGui"),
		landsAt = landsAt,
		expiresAt = expiresAt,
		model = model,
		body = body,
		canopy = buildCanopy(model, kind),
		label = Instance.new("TextLabel"),
		button = Instance.new("TextButton"),
		landed = workspace:GetServerTimeNow() >= landsAt,
	}
	model.PrimaryPart = body[1]
	model:PivotTo(CFrame.new(visual.position)) -- built at the origin, and far drops lie still
	model.Parent = workspace
	buildTag(visual)
	checkFriend(visual)
	visuals[hitbox] = visual
end

local function setTransparency(parts: { BasePart }, value: number)
	for _, part in parts do
		part.Transparency = value
	end
end

local function animate(visual: Visual, now: number, camPos: Vector3)
	if now < visual.landsAt then
		local alpha = (visual.landsAt - now) / settings.FallSeconds
		local sway = math.sin(now * 3) * 0.8 * alpha
		visual.model:PivotTo(
			CFrame.new(visual.position + Vector3.new(sway, settings.FallHeight * alpha, 0))
				* CFrame.Angles(0, 0, sway * 0.12)
		)
		return
	end
	local since = now - visual.landsAt
	if not visual.landed then
		visual.landed = true
		visual.billboard.Enabled = true
		SoundFx.Play(settings.LandSound, visual.position, 0.6)
	end
	setTransparency(visual.canopy, math.clamp(since / CANOPY_FADE_SECONDS, 0, 1))
	if since >= CANOPY_FADE_SECONDS then
		table.clear(visual.canopy) -- gone for good: stop updating it
		if (visual.position - camPos).Magnitude > TAG_DISTANCE then
			return
		end
	end
	local bounce = 0
	local bob = (math.sin(since * 2.2) + 1) * 0.3
	if since < BOUNCE_SECONDS then
		bounce = math.abs(math.sin(since * math.pi / (BOUNCE_SECONDS / 2)))
			* 1.4
			* (1 - since / BOUNCE_SECONDS)
		bob = 0
	end
	visual.model:PivotTo(
		CFrame.new(visual.position + Vector3.yAxis * (bounce + bob))
			* CFrame.Angles(0, since * 0.9, 0)
	)
	-- The fade warning: the drop blinks and says "Hurry!" before it goes.
	if since >= settings.FadeSeconds then
		setTransparency(visual.body, if math.floor(now * 6) % 2 == 0 then 0.65 else 0)
		visual.label.Text = "Hurry!"
	end
end

local function burst(position: Vector3, color: Color3, scale: number)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Ball
	ring.Size = Vector3.one * 1.5
	ring.Position = position
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Parent = workspace
	local confetti = Instance.new("ParticleEmitter")
	confetti.Texture = SPARKLE_TEXTURE
	confetti.LightEmission = 1
	confetti.Rate = 0
	confetti.Lifetime = NumberRange.new(0.5, 0.9)
	confetti.Speed = NumberRange.new(8, 16)
	confetti.SpreadAngle = Vector2.new(180, 180)
	confetti.Size = NumberSequence.new(0.7, 0)
	confetti.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	confetti.Parent = ring
	confetti:Emit(math.round(24 * scale))
	TweenService:Create(
		ring,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * 7 * scale, Transparency = 1 }
	):Play()
	task.delay(1, function()
		ring:Destroy()
	end)
end

local function removeVisual(hitbox: Instance)
	local visual = visuals[hitbox]
	if not visual then
		return
	end
	visuals[hitbox] = nil
	local model = visual.model
	-- The grab message can arrive just after the hitbox goes, so wait a moment before
	-- deciding between a pop (grabbed) and a fade (not grabbed in time).
	task.delay(GRAB_GRACE_SECONDS, function()
		if popped[visual.id] or not model.Parent then
			model:Destroy()
			return
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				TweenService:Create(part, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
		end
		task.delay(0.45, function()
			model:Destroy()
		end)
	end)
end

local function onGrabbed(id: any, position: any, kind: any, inner: any)
	if typeof(id) ~= "number" or typeof(position) ~= "Vector3" or typeof(kind) ~= "string" then
		return
	end
	popped[id] = true
	for hitbox, visual in visuals do
		if visual.id == id then
			visuals[hitbox] = nil
			visual.model:Destroy()
		end
	end
	task.delay(5, function()
		popped[id] = nil
	end)
	local isGift = kind == "GiftBox"
	burst(position, KIND_COLORS[kind] or GOLD, if isGift then 1.6 else 1)
	if isGift and typeof(inner) == "string" and KIND_COLORS[inner] then
		task.delay(0.15, burst, position + Vector3.yAxis * 1.5, KIND_COLORS[inner], 1)
	end
end

local function floatText(position: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position + Vector3.yAxis * 3
	anchor.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(220, 44)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = INK
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = player:FindFirstChildOfClass("PlayerGui")
	local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.5, function()
		gui:Destroy()
		anchor:Destroy()
	end)
end

-- Asks the server to grab; out of tap range it shows "Get closer!" instead of doing nothing.
requestGrab = function(visual: Visual)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not grabRemote then
		return
	end
	if (root.Position - visual.hitbox.Position).Magnitude > settings.TapRange then
		floatText(visual.position, "Get closer!", Color3.new(1, 1, 1))
		return
	end
	grabRemote:FireServer(visual.id)
end

-- A click that hit part of a drop's art grabs that drop. True when the click was consumed.
function DropsFx.TryGrab(hit: Instance): boolean
	for _, visual in visuals do
		if hit:IsDescendantOf(visual.model) then
			if not visual.landed then
				return false
			end
			if canGrab(visual.ownerId) then
				requestGrab(visual)
				return true
			end
			return false
		end
	end
	return false
end

local function onReward(position: any, text: any, kind: any, isGift: any)
	if typeof(position) ~= "Vector3" or typeof(text) ~= "string" or typeof(kind) ~= "string" then
		return
	end
	if isGift == true then
		SoundFx.Play(settings.GiftSound, position)
	end
	local sound = if kind == "CoinBag"
		then settings.CoinSound
		elseif kind == "GoldenSnack" then settings.GoldenSound
		elseif kind == "Notice" then settings.NoticeSound -- plain text, no reward sound
		else settings.SnackSound
	SoundFx.Play(sound, position)
	floatText(position, text, KIND_COLORS[kind] or GOLD)
end

local function oddsText(): string
	local lines = { "Surprise drops are free! What falls:" }
	for _, odds in DropMath.Odds() do
		local icon = KIND_ICONS[odds.id] or ""
		table.insert(
			lines,
			icon .. " " .. odds.name .. ": " .. DropMath.FormatPercent(odds.percent)
		)
	end
	local snack = DropMath.GiftSnackPercent()
	table.insert(
		lines,
		string.format(
			"🎁 holds a big Snack Pile (%s) or a big Coin Bag (%s)",
			DropMath.FormatPercent(snack),
			DropMath.FormatPercent(100 - snack)
		)
	)
	return table.concat(lines, "\n")
end

-- A small "Drop odds" button in the shared top-right stack, shown while one of your drops is out.
local function buildOddsPanel(): () -> ()
	local stack, gui = BoostsChip.RightStack()
	local toggle = Instance.new("TextButton")
	toggle.Name = "DropOddsToggle"
	toggle.LayoutOrder = 4
	toggle.Size = UDim2.fromOffset(
		UiStyle.Px(Config.Ui.DropOddsToggleWidthPx),
		UiStyle.Px(Config.Ui.DropOddsToggleHeightPx)
	)
	toggle.BackgroundColor3 = INK
	toggle.TextColor3 = Color3.new(1, 1, 1)
	toggle.Font = Enum.Font.GothamBold
	toggle.TextSize = UiStyle.Px(14)
	toggle.Text = "🎁 Drop odds"
	toggle.Visible = false
	Instance.new("UICorner").Parent = toggle
	toggle.Parent = stack

	local panel = Instance.new("ScrollingFrame")
	panel.Name = "DropOddsPanel"
	panel.AnchorPoint = Vector2.zero
	panel.BackgroundColor3 = INK
	panel.BackgroundTransparency = 0.1
	panel.BorderSizePixel = 0
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.ScrollingDirection = Enum.ScrollingDirection.Y
	panel.ScrollBarThickness = 4
	panel.Visible = false
	panel.ZIndex = 6
	Instance.new("UICorner").Parent = panel
	local oddsGrow = UiStyle.GrowWithHud(panel)
	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, -20, 0, Config.Ui.DropOddsPanelHeightPx)
	text.Position = UDim2.fromOffset(8, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.GothamMedium
	text.TextSize = 13
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = oddsText()
	text.ZIndex = panel.ZIndex
	text.Parent = panel
	panel.Parent = gui

	local function placePanel()
		local size = gui.AbsoluteSize
		local stackBottom = stack.AbsolutePosition.Y - gui.AbsolutePosition.Y + stack.AbsoluteSize.Y
		local rect = UiStyle.DropOddsPanelLayout(size.X, size.Y, UiStyle.TouchLayout(), stackBottom)
		panel.Position = UDim2.fromOffset(rect.left, rect.top)
		oddsGrow.Scale = UiStyle.CurrentScale()
		panel.Size = UDim2.fromOffset(rect.width / oddsGrow.Scale, rect.height / oddsGrow.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePanel)
	stack:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePanel)
	stack:GetPropertyChangedSignal("AbsolutePosition"):Connect(placePanel)
	placePanel()

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if panel.Visible then
			panel.CanvasPosition = Vector2.zero
			placePanel()
		end
	end)
	local function refresh()
		local mine = false
		for _, visual in visuals do
			mine = mine or visual.ownerId == player.UserId
		end
		-- Never share the screen with Upgrades, Store, Blob-dex or Wardrobe: hide and close.
		local show = mine and not PopupQueue.IsPanelOpen()
		toggle.Visible = show
		if not show then
			panel.Visible = false
		end
	end
	PopupQueue.OnTopPanelChanged(refresh)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	return refresh
end

function DropsFx.Init()
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "DropsFx")
	local grab = Startup.Wait(remotes, RemoteNames.GrabDrop, "DropsFx")
	local grabbed = Startup.Wait(remotes, RemoteNames.DropGrabbed, "DropsFx")
	local reward = Startup.Wait(remotes, RemoteNames.DropReward, "DropsFx")
	if grab and grab:IsA("RemoteEvent") then
		grabRemote = grab
	end
	if grabbed and grabbed:IsA("RemoteEvent") then
		grabbed.OnClientEvent:Connect(onGrabbed)
	end
	if reward and reward:IsA("RemoteEvent") then
		reward.OnClientEvent:Connect(onReward)
	end

	local refreshOdds = buildOddsPanel()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addVisual)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(removeVisual)
	for _, hitbox in CollectionService:GetTagged(TAG) do
		addVisual(hitbox)
	end
	local oddsAccum = 0
	RunService.RenderStepped:Connect(function(dt)
		local camera, now = workspace.CurrentCamera, workspace:GetServerTimeNow()
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		for _, visual in visuals do
			animate(visual, now, camPos)
		end
		oddsAccum += dt
		if oddsAccum >= 0.2 then
			oddsAccum = 0
			refreshOdds()
		end
	end)
end

return table.freeze(DropsFx)
