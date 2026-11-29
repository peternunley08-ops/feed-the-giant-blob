--!strict
-- Living Blob (M14): mood bubbles, expressive mood cues, eye tracking, and Yum Combo UI.
-- Complements BlobLife.luau without touching server blob parts or fighting BlobLife's loop:
-- overlays run right after BlobLife's BulkMoveTo CFrame update on each visible rig.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Startup = require(script.Parent.Startup)

type Mood = "Idle" | "Happy" | "Hungry" | "Stuffed" | "Ready" | "Sleepy" | "Proud"

type VisualBinding = {
	visual: Model,
	shape: Model,
	body: BasePart,
	eyeLeft: BasePart?,
	eyeRight: BasePart?,
	pupilLeft: BasePart?,
	pupilRight: BasePart?,
	mouth: BasePart?,
	tongue: BasePart?,
	parts: { BasePart },
	cframeConn: RBXScriptConnection,
	ancestryConn: RBXScriptConnection,
}

type BlobEntry = {
	model: Model,
	body: BasePart,
	owner: Player,
	bornAt: number,
	proudStart: number,
	proudUntil: number,
	awaySeconds: number,
	lastFoodAt: number,
	lastFeeder: Player?,
	lastFeederAt: number,
	mood: Mood,
	gazeDir: Vector2,
	trackBlend: number,
	appliedFrame: number,
	billboard: BillboardGui,
	bubbleFrame: Frame,
	bubbleLabel: TextLabel,
	bubbleScale: UIScale,
	cheekLeft: Part,
	cheekRight: Part,
	binding: VisualBinding?,
	conns: { RBXScriptConnection },
}

local BlobMood = {}
local localPlayer = Players.LocalPlayer
local started = false

local SCAN_INTERVAL = 0.5
local HAPPY_SECONDS = 3
local FEEDER_MEMORY_SECONDS = 4
local PROUD_SPIN_SECONDS = 1.0
local VISUAL_MATCH_RADIUS = 20
local EYE_TRACK_SPEED = 8
local COMBO_MILESTONES: { [number]: { text: string, size: Vector2, color: Color3 } } = {
	[5] = {
		text = "x5 YUM!",
		size = Vector2.new(124, 38),
		color = Color3.fromRGB(165, 255, 110),
	},
	[10] = {
		text = "x10 YUM!!",
		size = Vector2.new(146, 44),
		color = Color3.fromRGB(255, 211, 65),
	},
	[25] = {
		text = "x25 MEGA YUM!!",
		size = Vector2.new(182, 50),
		color = Color3.fromRGB(255, 125, 200),
	},
	[50] = {
		text = "x50 MAX YUM!!!",
		size = Vector2.new(204, 56),
		color = Color3.fromRGB(115, 245, 255),
	},
}

local MOOD_STYLES: { [Mood]: { text: string, bg: Color3, fg: Color3 }? } = {
	Proud = {
		text = "NEW!",
		bg = Color3.fromRGB(255, 211, 65),
		fg = Color3.fromRGB(38, 26, 62),
	},
	Ready = {
		text = "FULL - POP ME!",
		bg = Color3.fromRGB(255, 211, 65),
		fg = Color3.fromRGB(38, 26, 62),
	},
	Sleepy = {
		text = "Zzz - feed me to wake me!",
		bg = Color3.fromRGB(72, 66, 128),
		fg = Color3.fromRGB(224, 232, 255),
	},
	Hungry = {
		text = "HUNGRY!",
		bg = Color3.fromRGB(245, 108, 66),
		fg = Color3.new(1, 1, 1),
	},
	Stuffed = {
		text = "SO FULL!",
		bg = Color3.fromRGB(228, 92, 164),
		fg = Color3.new(1, 1, 1),
	},
	Happy = nil,
	Idle = nil,
}

local entries: { [Model]: BlobEntry } = {}
local visualOwner: { [Model]: BlobEntry } = {}
local lastFedTargetModel: Model? = nil
local fxFolder: Folder? = nil
local moodGui: ScreenGui? = nil
local frameId = 0

local function makeCheekPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	return part
end

local function createMoodBubble(
	gui: ScreenGui,
	body: BasePart
): (BillboardGui, Frame, TextLabel, UIScale)
	-- Centered on the same anchor as HudController's progress bar (body.Size.Y / 2 + 2),
	-- with the pill pinned at the top of a 112px container so it stays cleanly above the bar
	-- at every blob scale and camera distance.
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "MoodBubble"
	billboard.Adornee = body
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Size = UDim2.fromOffset(188, 112)
	billboard.StudsOffsetWorldSpace = Vector3.yAxis * (body.Size.Y / 2 + 2)
	billboard.Enabled = false
	billboard.Parent = gui

	local frame = Instance.new("Frame")
	frame.Name = "Pill"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 2)
	frame.Size = UDim2.fromScale(1, 0.25)
	frame.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(30, 24, 56)
	stroke.Thickness = 2
	stroke.Parent = frame

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -12, 1, -4)
	label.Position = UDim2.fromOffset(6, 2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.Active = false
	label.Parent = frame

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 15
	textLimit.MinTextSize = 9
	textLimit.Parent = label

	return billboard, frame, label, scale
end

local function characterAnchor(targetPlayer: Player): Vector3?
	local character = targetPlayer.Character
	if not character then
		return nil
	end
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function characterRoot(targetPlayer: Player): BasePart?
	local character = targetPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function chooseGazeTarget(entry: BlobEntry, now: number): Vector3?
	local origin = entry.body.Position
	local maxRange = Config.FeedRange + 15
	if entry.lastFeeder and now - entry.lastFeederAt <= FEEDER_MEMORY_SECONDS then
		if entry.lastFeeder.Parent == Players then
			local pos = characterAnchor(entry.lastFeeder)
			if pos and (pos - origin).Magnitude <= maxRange + 10 then
				return pos
			end
		end
	end

	local bestPos: Vector3? = nil
	local bestDist = maxRange
	for _, member in Players:GetPlayers() do
		local pos = characterAnchor(member)
		if pos then
			local dist = (pos - origin).Magnitude
			if dist < bestDist or (dist == bestDist and member == entry.owner) then
				bestDist = dist
				bestPos = pos
			end
		end
	end
	return bestPos
end

local function hideCheeks(entry: BlobEntry)
	if entry.cheekLeft.Parent ~= nil then
		entry.cheekLeft.Parent = nil
	end
	if entry.cheekRight.Parent ~= nil then
		entry.cheekRight.Parent = nil
	end
end

local function unbindVisual(entry: BlobEntry)
	local binding = entry.binding
	if not binding then
		return
	end
	entry.binding = nil
	if visualOwner[binding.visual] == entry then
		visualOwner[binding.visual] = nil
	end
	binding.cframeConn:Disconnect()
	binding.ancestryConn:Disconnect()
	hideCheeks(entry)
end

local function destroyEntry(model: Model)
	local entry = entries[model]
	if not entry then
		return
	end
	entries[model] = nil
	unbindVisual(entry)
	for _, conn in entry.conns do
		conn:Disconnect()
	end
	entry.billboard:Destroy()
	entry.cheekLeft:Destroy()
	entry.cheekRight:Destroy()
	if lastFedTargetModel == model then
		lastFedTargetModel = nil
	end
end

local function shiftPupil(
	eye: BasePart,
	pupil: BasePart,
	gaze: Vector2,
	blend: number,
	sleepy: boolean
)
	local eyeSquash = math.clamp(eye.Size.Y / math.max(eye.Size.X, 0.001), 0, 1.2)
	local maxShift = math.max(0, (eye.Size.X - pupil.Size.X) * 0.5 * 0.65)
	if maxShift <= 0 then
		return
	end

	local eyeLocal = eye.CFrame:PointToObjectSpace(pupil.Position)
	local targetX = math.clamp(gaze.X, -1, 1) * maxShift
	local targetY = math.clamp(gaze.Y, -1, 1) * maxShift * eyeSquash
	if sleepy then
		targetY = -maxShift * 0.35 * eyeSquash
	end

	local finalX = eyeLocal.X + (targetX - eyeLocal.X) * blend
	local finalY = eyeLocal.Y + (targetY - eyeLocal.Y) * blend
	local clamped = Vector2.new(finalX, finalY / math.max(eyeSquash, 0.05))
	if clamped.Magnitude > maxShift then
		clamped = clamped.Unit * maxShift
		finalX = clamped.X
		finalY = clamped.Y * eyeSquash
	end

	local worldPos = eye.CFrame:PointToWorldSpace(Vector3.new(finalX, finalY, eyeLocal.Z))
	pupil.CFrame = CFrame.new(worldPos) * pupil.CFrame.Rotation
end

local function applyVisualOverlay(entry: BlobEntry)
	local binding = entry.binding
	if not binding or entry.appliedFrame == frameId or binding.visual.Parent ~= workspace then
		return
	end
	entry.appliedFrame = frameId

	local now = os.clock()
	local mood = entry.mood
	local visualBody = binding.body
	local bodyScale = visualBody.Size.Y / math.max(Config.BlobBaseSize, 1)

	-- 1. Sleepy drowsy eyelids (layer cleanly with BlobLife's blinks).
	if mood == "Sleepy" then
		if binding.eyeLeft then
			binding.eyeLeft.Size = Vector3.new(
				binding.eyeLeft.Size.X,
				binding.eyeLeft.Size.Y * 0.45,
				binding.eyeLeft.Size.Z
			)
		end
		if binding.eyeRight then
			binding.eyeRight.Size = Vector3.new(
				binding.eyeRight.Size.X,
				binding.eyeRight.Size.Y * 0.45,
				binding.eyeRight.Size.Z
			)
		end
		if binding.pupilLeft then
			binding.pupilLeft.Size = Vector3.new(
				binding.pupilLeft.Size.X,
				binding.pupilLeft.Size.Y * 0.45,
				binding.pupilLeft.Size.Z
			)
		end
		if binding.pupilRight then
			binding.pupilRight.Size = Vector3.new(
				binding.pupilRight.Size.X,
				binding.pupilRight.Size.Y * 0.45,
				binding.pupilRight.Size.Z
			)
		end
	end

	-- 2. Eye tracking toward nearest feeder/player (yields to BlobLife while food flies in).
	if entry.trackBlend > 0.01 then
		local sleepy = mood == "Sleepy"
		if binding.eyeLeft and binding.pupilLeft then
			shiftPupil(binding.eyeLeft, binding.pupilLeft, entry.gazeDir, entry.trackBlend, sleepy)
		end
		if binding.eyeRight and binding.pupilRight then
			shiftPupil(
				binding.eyeRight,
				binding.pupilRight,
				entry.gazeDir,
				entry.trackBlend,
				sleepy
			)
		end
	end

	-- 3. Hungry tongue peek (only when not mid-chomp).
	if mood == "Hungry" and binding.tongue and now - entry.lastFoodAt > 0.6 then
		local pant = (math.sin(now * 6) + 1) * 0.5
		local tongue = binding.tongue
		tongue.Size =
			Vector3.new(tongue.Size.X, tongue.Size.Y, tongue.Size.Z * (1.28 + pant * 0.16))
		tongue.CFrame = tongue.CFrame
			* CFrame.new(0, -0.18 * bodyScale, (0.36 + pant * 0.14) * bodyScale)
	end

	-- 4. Happy lively hop or Proud celebratory spin across all Shape parts.
	local extraLift = 0
	local spinAngle = 0
	if mood == "Happy" then
		extraLift = math.abs(math.sin(now * 10)) * 0.16 * bodyScale
	elseif mood == "Proud" then
		local spinProgress = math.clamp((now - entry.proudStart) / PROUD_SPIN_SECONDS, 0, 1)
		if spinProgress < 1 then
			local eased = 1 - (1 - spinProgress) ^ 3
			spinAngle = eased * math.pi * 2
			extraLift = math.sin(spinProgress * math.pi) * 0.45 * bodyScale
		end
	end

	if extraLift > 0 or spinAngle ~= 0 then
		local pivot = visualBody.Position
		local transform = CFrame.new(pivot + Vector3.yAxis * extraLift)
			* CFrame.Angles(0, spinAngle, 0)
			* CFrame.new(-pivot)
		for _, part in binding.parts do
			part.CFrame = transform * part.CFrame
		end
	end

	-- 5. Stuffed puffed cheeks (cosmetic cheek spheres positioned cleanly on the blob's face).
	if mood == "Stuffed" and fxFolder then
		local puff = 1 + math.sin(now * 9) * 0.08
		local cheekSize = Vector3.one * (1.35 * bodyScale * puff)
		local cheekColor = visualBody.Color:Lerp(Color3.fromRGB(255, 148, 178), 0.35)
		local bodyFrame = visualBody.CFrame
		entry.cheekLeft.Color = cheekColor
		entry.cheekRight.Color = cheekColor
		entry.cheekLeft.Size = cheekSize
		entry.cheekRight.Size = cheekSize
		entry.cheekLeft.Transparency = 0
		entry.cheekRight.Transparency = 0
		entry.cheekLeft.CFrame = bodyFrame
			* CFrame.new(-1.85 * bodyScale, -0.55 * bodyScale, 2.25 * bodyScale)
		entry.cheekRight.CFrame = bodyFrame
			* CFrame.new(1.85 * bodyScale, -0.55 * bodyScale, 2.25 * bodyScale)
		if entry.cheekLeft.Parent ~= fxFolder then
			entry.cheekLeft.Parent = fxFolder
		end
		if entry.cheekRight.Parent ~= fxFolder then
			entry.cheekRight.Parent = fxFolder
		end
	else
		hideCheeks(entry)
	end
end

local function findPart(parent: Instance, name: string): BasePart?
	local child = parent:FindFirstChild(name)
	return if child and child:IsA("BasePart") then child else nil
end

local function tryBindVisual(visual: Instance)
	if not visual:IsA("Model") or visual.Name ~= "BlobLife" or visual.Parent ~= workspace then
		return
	end
	if visualOwner[visual] then
		return
	end
	local shape = visual:FindFirstChild("Shape")
	if not shape or not shape:IsA("Model") then
		return
	end
	local visualBody = findPart(shape, "Body")
	if not visualBody then
		return
	end

	local bestEntry: BlobEntry? = nil
	local bestDist = VISUAL_MATCH_RADIUS
	local vPos = visualBody.Position
	for _, entry in entries do
		if not entry.binding then
			local delta = entry.body.Position - vPos
			local xz = Vector2.new(delta.X, delta.Z).Magnitude
			if xz < bestDist then
				bestDist = xz
				bestEntry = entry
			end
		end
	end
	if not bestEntry then
		return
	end

	local parts: { BasePart } = {}
	for _, child in shape:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	local triggerPart = parts[#parts] or visualBody

	local entry = bestEntry
	local binding: VisualBinding
	binding = {
		visual = visual,
		shape = shape,
		body = visualBody,
		eyeLeft = findPart(shape, "EyeLeft"),
		eyeRight = findPart(shape, "EyeRight"),
		pupilLeft = findPart(shape, "PupilLeft"),
		pupilRight = findPart(shape, "PupilRight"),
		mouth = findPart(shape, "Mouth"),
		tongue = findPart(shape, "Tongue"),
		parts = parts,
		cframeConn = triggerPart:GetPropertyChangedSignal("CFrame"):Connect(function()
			applyVisualOverlay(entry)
		end),
		ancestryConn = visual.AncestryChanged:Connect(function(_, parent)
			if parent ~= workspace then
				unbindVisual(entry)
			end
		end),
	}

	entry.binding = binding
	visualOwner[visual] = entry
end

local function computeMood(entry: BlobEntry, now: number, serverNow: number): Mood
	if now < entry.proudUntil then
		return "Proud"
	end
	if entry.model:GetAttribute("ReadyToPop") == true then
		return "Ready"
	end
	local lastFedAttr = entry.model:GetAttribute("LastFedAt")
	local lastFed = if typeof(lastFedAttr) == "number" then lastFedAttr else nil
	if lastFed and serverNow - lastFed < HAPPY_SECONDS then
		return "Happy"
	end
	if entry.awaySeconds >= Config.BlobSleepySeconds then
		return "Sleepy"
	end

	local hungryRef = if lastFed then math.max(lastFed, entry.bornAt) else entry.bornAt
	if serverNow - hungryRef >= Config.BlobHungrySeconds then
		return "Hungry"
	end

	local mass = entry.owner:GetAttribute("Mass")
	local popMass = entry.owner:GetAttribute("PopMass")
	if
		typeof(mass) == "number"
		and typeof(popMass) == "number"
		and popMass > 0
		and mass / popMass >= Config.BlobStuffedRatio
	then
		return "Stuffed"
	end

	return "Idle"
end

local function applyMoodBubble(entry: BlobEntry, mood: Mood, now: number)
	entry.billboard.StudsOffsetWorldSpace = Vector3.yAxis * (entry.body.Size.Y / 2 + 2)
	local style = MOOD_STYLES[mood]
	if not style then
		entry.billboard.Enabled = false
		return
	end
	entry.billboard.Enabled = true
	entry.bubbleLabel.Text = style.text
	entry.bubbleFrame.BackgroundColor3 = style.bg
	entry.bubbleLabel.TextColor3 = style.fg
	if mood == "Ready" then
		entry.bubbleScale.Scale = 1 + math.sin(now * 8) * 0.08
	elseif mood == "Sleepy" then
		entry.bubbleScale.Scale = 0.96 + math.sin(now * 2.5) * 0.04
	else
		entry.bubbleScale.Scale = 1
	end
end

local function registerBlob(blob: Model, owner: Player)
	if entries[blob] or not moodGui then
		return
	end
	local body = blob:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then
		return
	end

	local billboard, frame, label, scale = createMoodBubble(moodGui, body)
	local entry: BlobEntry = {
		model = blob,
		body = body,
		owner = owner,
		bornAt = workspace:GetServerTimeNow(),
		proudStart = -math.huge,
		proudUntil = -math.huge,
		awaySeconds = 0,
		lastFoodAt = -math.huge,
		lastFeeder = nil,
		lastFeederAt = -math.huge,
		mood = "Idle",
		gazeDir = Vector2.zero,
		trackBlend = 1,
		appliedFrame = -1,
		billboard = billboard,
		bubbleFrame = frame,
		bubbleLabel = label,
		bubbleScale = scale,
		cheekLeft = makeCheekPart("CheekLeft"),
		cheekRight = makeCheekPart("CheekRight"),
		binding = nil,
		conns = {},
	}

	local lastPops = owner:GetAttribute("Pops")
	table.insert(
		entry.conns,
		owner:GetAttributeChangedSignal("Pops"):Connect(function()
			local pops = owner:GetAttribute("Pops")
			if typeof(pops) == "number" and typeof(lastPops) == "number" and pops > lastPops then
				local now = os.clock()
				entry.bornAt = workspace:GetServerTimeNow()
				entry.proudStart = now
				entry.proudUntil = now + Config.BlobProudSeconds
				entry.awaySeconds = 0
			end
			lastPops = pops
		end)
	)

	table.insert(
		entry.conns,
		blob:GetAttributeChangedSignal("LastFedAt"):Connect(function()
			entry.awaySeconds = 0
		end)
	)

	table.insert(
		entry.conns,
		blob.AncestryChanged:Connect(function(_, parent)
			if not parent or not blob:IsDescendantOf(workspace) then
				destroyEntry(blob)
			end
		end)
	)

	entries[blob] = entry
end

local function scanBlobs()
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	for _, plot in CollectionService:GetTagged("Plot") do
		if plot:IsA("Model") and plot:IsDescendantOf(map) then
			local blob = plot:FindFirstChild("Blob")
			if blob and blob:IsA("Model") and not entries[blob] then
				local userId = blob:GetAttribute("OwnerUserId")
				local owner = if typeof(userId) == "number"
					then Players:GetPlayerByUserId(userId)
					else nil
				if owner then
					registerBlob(blob, owner)
				end
			end
		end
	end
	for _, child in workspace:GetChildren() do
		if child.Name == "BlobLife" then
			tryBindVisual(child)
		end
	end
end

local function findEntryForOwner(owner: Player): BlobEntry?
	for _, entry in entries do
		if entry.owner == owner then
			return entry
		end
	end
	return nil
end

local function spawnYumWorldPopup(gui: ScreenGui, comboCount: number)
	local milestone = COMBO_MILESTONES[comboCount]
	if not milestone then
		return
	end
	local targetEntry = if lastFedTargetModel then entries[lastFedTargetModel] else nil
	if not targetEntry then
		targetEntry = findEntryForOwner(localPlayer)
	end
	if not targetEntry or not targetEntry.body:IsDescendantOf(workspace) then
		return
	end

	local body = targetEntry.body
	local popup = Instance.new("BillboardGui")
	popup.Name = "YumMilestonePopup"
	popup.Adornee = body
	popup.AlwaysOnTop = true
	popup.Size = UDim2.fromOffset(milestone.size.X, milestone.size.Y)
	local startOffset = Vector3.yAxis * (body.Size.Y / 2 + 3.5)
	popup.StudsOffsetWorldSpace = startOffset
	popup.Parent = gui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = milestone.text
	label.TextColor3 = milestone.color
	label.TextStrokeColor3 = Color3.fromRGB(30, 20, 50)
	label.TextStrokeTransparency = 0
	label.Active = false
	label.Parent = popup

	local scale = Instance.new("UIScale")
	scale.Scale = 0.65
	scale.Parent = label

	TweenService:Create(
		scale,
		TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.12 }
	):Play()
	TweenService:Create(
		popup,
		TweenInfo.new(1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = startOffset + Vector3.yAxis * 5 }
	):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.5),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()

	Debris:AddItem(popup, 1.15)
end

local function setupComboHud(gui: ScreenGui)
	local pill = Instance.new("Frame")
	pill.Name = "YumComboPill"
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position = UDim2.fromScale(0.5, 0.86)
	pill.Size = UDim2.fromOffset(162, 34)
	pill.BackgroundColor3 = Color3.fromRGB(34, 24, 62)
	pill.BackgroundTransparency = 0.1
	pill.BorderSizePixel = 0
	pill.Active = false
	pill.Visible = false
	pill.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(176, 36)
	sizeLimit.Parent = pill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 211, 65)
	stroke.Thickness = 2
	stroke.Parent = pill

	local pillScale = Instance.new("UIScale")
	pillScale.Scale = 1
	pillScale.Parent = pill

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -16, 1, -4)
	label.Position = UDim2.fromOffset(8, 2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 232, 128)
	label.TextStrokeColor3 = Color3.fromRGB(24, 16, 44)
	label.TextStrokeTransparency = 0.2
	label.Text = ""
	label.Active = false
	label.Parent = pill

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 17
	textLimit.MinTextSize = 11
	textLimit.Parent = label

	local activeTween: Tween? = nil
	local lastShownCombo = 0

	local function comboColor(count: number): Color3
		if count >= 50 then
			return Color3.fromRGB(115, 245, 255)
		elseif count >= 25 then
			return Color3.fromRGB(255, 125, 200)
		elseif count >= 10 then
			return Color3.fromRGB(255, 211, 65)
		elseif count >= 5 then
			return Color3.fromRGB(165, 255, 110)
		end
		return Color3.fromRGB(245, 248, 255)
	end

	local function updateCombo()
		local raw = localPlayer:GetAttribute("YumCombo")
		local count = if typeof(raw) == "number" then math.floor(raw) else 0
		if count < 2 then
			pill.Visible = false
			lastShownCombo = count
			return
		end

		local bonusPct =
			math.round(math.min(count * Config.YumComboMassPerStack, Config.YumComboMaxBonus) * 100)
		local color = comboColor(count)
		label.Text = string.format("x%d YUM! +%d%%", count, bonusPct)
		label.TextColor3 = color
		stroke.Color = color
		pill.Visible = true

		if count > lastShownCombo then
			if activeTween then
				activeTween:Cancel()
			end
			local isMilestone = COMBO_MILESTONES[count] ~= nil
			pillScale.Scale = if isMilestone then 1.32 else 1.12
			activeTween = TweenService:Create(
				pillScale,
				TweenInfo.new(
					if isMilestone then 0.28 else 0.14,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out
				),
				{ Scale = 1 }
			)
			if activeTween then
				activeTween:Play()
			end
			if isMilestone then
				spawnYumWorldPopup(gui, count)
			end
		end
		lastShownCombo = count
	end

	localPlayer:GetAttributeChangedSignal("YumCombo"):Connect(updateCombo)
	updateCombo()
end

function BlobMood.Init()
	if started then
		return
	end
	started = true

	local playerGui = Startup.Wait(localPlayer, "PlayerGui", "BlobMood")
	if not playerGui or not playerGui:IsA("PlayerGui") then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BlobMoodUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = playerGui
	moodGui = gui

	local folder = Instance.new("Folder")
	folder.Name = "BlobMoodFX"
	folder.Parent = workspace
	fxFolder = folder

	setupComboHud(gui)

	task.spawn(function()
		local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "BlobMood")
		local foodThrown = Startup.Wait(remotes, RemoteNames.FoodThrown, "BlobMood")
		if not foodThrown or not foodThrown:IsA("RemoteEvent") then
			return
		end
		foodThrown.OnClientEvent:Connect(function(thrower: any, owner: any)
			if
				typeof(thrower) ~= "Instance"
				or not thrower:IsA("Player")
				or typeof(owner) ~= "Instance"
				or not owner:IsA("Player")
			then
				return
			end
			local entry = findEntryForOwner(owner)
			if entry then
				local now = os.clock()
				entry.lastFoodAt = now
				entry.lastFeeder = thrower
				entry.lastFeederAt = now
				entry.awaySeconds = 0
				if thrower == localPlayer then
					lastFedTargetModel = entry.model
				end
			end
		end)
	end)

	workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "BlobLife" then
			task.defer(tryBindVisual, child)
		end
	end)

	Players.PlayerRemoving:Connect(function(leaving: Player)
		for model, entry in entries do
			if entry.owner == leaving then
				destroyEntry(model)
			elseif entry.lastFeeder == leaving then
				entry.lastFeeder = nil
			end
		end
	end)

	RunService:BindToRenderStep("BlobMoodFrame", Enum.RenderPriority.First.Value, function()
		frameId += 1
	end)

	local nextScan = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		local serverNow = workspace:GetServerTimeNow()
		if now >= nextScan then
			nextScan = now + SCAN_INTERVAL
			scanBlobs()
		end

		local flightDuration = Config.BlobLife.FlightDuration
		for model, entry in entries do
			if
				entry.owner.Parent ~= Players
				or not model:IsDescendantOf(workspace)
				or entry.body.Parent ~= model
			then
				destroyEntry(model)
				continue
			end

			local ownerRoot = characterRoot(entry.owner)
			if
				not ownerRoot
				or (ownerRoot.Position - entry.body.Position).Magnitude
					> Config.BlobSleepyDistance
			then
				entry.awaySeconds += dt
			else
				entry.awaySeconds = 0
			end

			entry.mood = computeMood(entry, now, serverNow)
			applyMoodBubble(entry, entry.mood, now)

			-- Smoothly blend out player eye tracking while food is flying so BlobLife tracks the food.
			local foodInFlight = now - entry.lastFoodAt < flightDuration
			local targetBlend = if foodInFlight then 0 else 1
			entry.trackBlend += (targetBlend - entry.trackBlend) * math.min(1, dt * 10)

			local targetPos = chooseGazeTarget(entry, now)
			local desiredGaze = Vector2.zero
			if targetPos then
				local refFrame = if entry.binding
					then entry.binding.body.CFrame
					else entry.body.CFrame
				local localOffset = refFrame:PointToObjectSpace(targetPos)
				local horiz = Vector2.new(localOffset.X, localOffset.Y)
				local denom = math.max(horiz.Magnitude, math.max(localOffset.Z, 4))
				if denom > 0 then
					desiredGaze = Vector2.new(
						math.clamp(localOffset.X / denom, -1, 1),
						math.clamp(localOffset.Y / denom, -0.75, 0.75)
					)
				end
			end
			local alpha = 1 - math.exp(-EYE_TRACK_SPEED * dt)
			entry.gazeDir = entry.gazeDir:Lerp(desiredGaze, alpha)
		end
	end)
end

return table.freeze(BlobMood)
