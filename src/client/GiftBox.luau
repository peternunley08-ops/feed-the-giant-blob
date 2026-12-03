--!strict
-- Client-side Day-1 welcome gift box on the player's plot and Daily Streak celebration toast.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyMath = require(ReplicatedStorage.Shared.DailyMath)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PopupQueue = require(script.Parent.PopupQueue)
local Startup = require(script.Parent.Startup)

local player = Players.LocalPlayer
local random = Random.new()

local CLOSE_ACTION = "DailyStreakToastClose"
local TOAST_DURATION_SECONDS = 5
-- A toast brought back after a panel closes stays at least this long, so it can be read.
local MIN_RESUME_SECONDS = 1.5
local DROP_HEIGHT = 7
local DROP_SECONDS = 0.45

local BOX_RED = Color3.fromRGB(255, 77, 109)
local LID_PINK = Color3.fromRGB(255, 118, 148)
local GOLD = Color3.fromRGB(255, 204, 62)
local UI_GRAPE = Color3.fromRGB(56, 44, 87)
local CLOSE_BG = Color3.fromRGB(95, 42, 165)
local SAVER_MINT = Color3.fromRGB(140, 245, 185)
local DAY7_SKY = Color3.fromRGB(165, 235, 255)

local GiftBox = {}
local started = false

local function numberAttribute(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

local function findTaggedPart(plot: Instance, tag: string): BasePart?
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and part:IsDescendantOf(plot) then
			return part
		end
	end
	return nil
end

local function findOwnedPlot(): Model?
	for _, plot in CollectionService:GetTagged("Plot") do
		if plot:IsA("Model") then
			local blob = plot:FindFirstChild("Blob")
			if blob and blob:GetAttribute("OwnerUserId") == player.UserId then
				return plot
			end
		end
	end
	return nil
end

local function computeBoxCFrame(plot: Model): CFrame?
	local anchor = findTaggedPart(plot, "BlobAnchor")
	local spawnPart = findTaggedPart(plot, "PlotSpawn")
	if not anchor or not spawnPart then
		return nil
	end

	local delta = spawnPart.Position - anchor.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local facing = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local right = facing:Cross(Vector3.yAxis)

	-- Offset forward and to the side on the plot pad so it never overlaps the blob or PopButton.
	local flatPos = anchor.Position + facing * 15 + right * 11
	local pad = plot:FindFirstChild("Pad")
	local groundY = if pad and pad:IsA("BasePart")
		then pad.Position.Y + pad.Size.Y / 2
		else spawnPart.Position.Y + spawnPart.Size.Y / 2
	local centerPos = Vector3.new(flatPos.X, groundY + 1.65, flatPos.Z)
	return CFrame.lookAlong(centerPos, facing)
end

local function playSparkleBurst(center: Vector3)
	if PopImpact.ReducedMotion() then
		return
	end
	for index = 1, 14 do
		local piece = Instance.new("Part")
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanTouch = false
		piece.CanQuery = false
		piece.CastShadow = false
		piece.Material = Enum.Material.Neon
		piece.Shape = if index % 3 == 0 then Enum.PartType.Ball else Enum.PartType.Block
		piece.Size = Vector3.new(0.45, 0.45, 0.45)
		piece.Color = if index % 2 == 0 then GOLD else Color3.fromHSV(random:NextNumber(), 0.7, 1)
		piece.Position = center
		piece.Parent = workspace

		local offset = Vector3.new(
			random:NextNumber(-5, 5),
			random:NextNumber(2.5, 6.5),
			random:NextNumber(-5, 5)
		)
		local duration = random:NextNumber(0.45, 0.75)
		TweenService
			:Create(
				piece,
				TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
				{
					CFrame = CFrame.new(center + offset) * CFrame.Angles(
						random:NextNumber(0, 6),
						random:NextNumber(0, 6),
						random:NextNumber(0, 6)
					),
					Transparency = 1,
				}
			)
			:Play()
		Debris:AddItem(piece, duration)
	end
end

local function makeBoxPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	cframe: CFrame,
	canQuery: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = canQuery
	part.CastShadow = false
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function buildGiftBoxModel(baseCFrame: CFrame, onActivate: () -> ()): Model
	local model = Instance.new("Model")
	model.Name = "WelcomeGiftBox"

	local base = makeBoxPart(
		model,
		"Base",
		Vector3.new(3, 2.6, 3),
		BOX_RED,
		Enum.Material.SmoothPlastic,
		baseCFrame,
		true
	)
	model.PrimaryPart = base

	makeBoxPart(
		model,
		"Lid",
		Vector3.new(3.4, 0.65, 3.4),
		LID_PINK,
		Enum.Material.SmoothPlastic,
		baseCFrame * CFrame.new(0, 1.55, 0),
		true
	)
	makeBoxPart(
		model,
		"RibbonX",
		Vector3.new(3.12, 2.68, 0.55),
		GOLD,
		Enum.Material.SmoothPlastic,
		baseCFrame,
		false
	)
	makeBoxPart(
		model,
		"RibbonZ",
		Vector3.new(0.55, 2.68, 3.12),
		GOLD,
		Enum.Material.SmoothPlastic,
		baseCFrame,
		false
	)
	makeBoxPart(
		model,
		"LidRibbonX",
		Vector3.new(3.48, 0.72, 0.55),
		GOLD,
		Enum.Material.SmoothPlastic,
		baseCFrame * CFrame.new(0, 1.55, 0),
		false
	)
	makeBoxPart(
		model,
		"LidRibbonZ",
		Vector3.new(0.55, 0.72, 3.48),
		GOLD,
		Enum.Material.SmoothPlastic,
		baseCFrame * CFrame.new(0, 1.55, 0),
		false
	)
	makeBoxPart(
		model,
		"BowLeft",
		Vector3.new(1.1, 0.55, 0.45),
		GOLD,
		Enum.Material.SmoothPlastic,
		baseCFrame * CFrame.new(-0.55, 2.15, 0) * CFrame.Angles(0, 0, math.rad(25)),
		false
	)
	makeBoxPart(
		model,
		"BowRight",
		Vector3.new(1.1, 0.55, 0.45),
		GOLD,
		Enum.Material.SmoothPlastic,
		baseCFrame * CFrame.new(0.55, 2.15, 0) * CFrame.Angles(0, 0, math.rad(-25)),
		false
	)
	local knot = makeBoxPart(
		model,
		"BowKnot",
		Vector3.new(0.55, 0.55, 0.55),
		GOLD,
		Enum.Material.Neon,
		baseCFrame * CFrame.new(0, 2.08, 0),
		false
	)
	knot.Shape = Enum.PartType.Ball

	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = GOLD
	sparkles.Parent = base

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "GiftLabel"
	billboard.Adornee = base
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 90
	billboard.Size = UDim2.fromOffset(104, 34)
	billboard.StudsOffsetWorldSpace = Vector3.yAxis * 3.5
	billboard.Parent = base

	local badge = Instance.new("TextLabel")
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = UI_GRAPE
	badge.TextColor3 = GOLD
	badge.Font = Enum.Font.FredokaOne
	badge.TextScaled = true
	badge.Text = "Day 1!"
	badge.Parent = billboard
	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0, 10)
	badgeCorner.Parent = badge
	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Color = GOLD
	badgeStroke.Thickness = 2
	badgeStroke.Parent = badge
	local badgeLimit = Instance.new("UITextSizeConstraint")
	badgeLimit.MaxTextSize = 20
	badgeLimit.Parent = badge

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Day 1 Gift"
	-- E is the POP key at the blob, so the gift uses F.
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = base
	prompt.Triggered:Connect(onActivate)

	local clickDetector = Instance.new("ClickDetector")
	clickDetector.MaxActivationDistance = 64
	clickDetector.Parent = model
	clickDetector.MouseClick:Connect(onActivate)

	model.Parent = workspace
	return model
end

type ShowToast = (number, number, boolean) -> ()

-- Returns show(day, coins, usedSaver), suspend(isSuspended) and isShowing() for the queue.
local function createToastController(
	playerGui: Instance
): (ShowToast, (boolean) -> (), () -> boolean)
	local gui = Instance.new("ScreenGui")
	gui.Name = "DailyStreakToast"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.Parent = playerGui

	local card = Instance.new("Frame")
	card.Name = "ToastCard"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 96)
	card.Size = UDim2.fromScale(0.9, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = UI_GRAPE
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(340, 260)
	sizeLimit.Parent = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Parent = card

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = card

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundTransparency = 1
	header.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -64, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = ""
	title.Parent = header
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = 24
	titleLimit.Parent = title

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.fromScale(1, 0.5)
	closeButton.Size = UDim2.fromOffset(56, 56)
	closeButton.BackgroundColor3 = CLOSE_BG
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextSize = 16
	closeButton.Text = "X"
	closeButton.Parent = header
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = closeButton

	local function makeDetailLabel(name: string, order: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 15
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = color
		label.Text = ""
		label.Parent = card
		return label
	end

	local coinsLabel = makeDetailLabel("CoinsLine", 2, GOLD)
	local saverLabel = makeDetailLabel("SaverLine", 3, SAVER_MINT)
	local day7Label = makeDetailLabel("Day7Line", 4, DAY7_SKY)
	local goalLabel = makeDetailLabel("GoalLine", 5, GOLD)

	local toastToken = 0
	-- When the toast's auto-close timer runs out (os.clock), and how much was left at suspend.
	local toastEndsAt = 0
	local toastRemaining = 0
	local function dismiss()
		toastToken += 1
		card.Visible = false
		ContextActionService:UnbindAction(CLOSE_ACTION)
		PopupQueue.Closed("DailyGift")
	end

	closeButton.Activated:Connect(dismiss)
	gui.Destroying:Connect(dismiss)

	local function bindClose()
		ContextActionService:UnbindAction(CLOSE_ACTION)
		ContextActionService:BindAction(
			CLOSE_ACTION,
			function(_actionName: string, inputState: Enum.UserInputState)
				if inputState == Enum.UserInputState.Begin and card.Visible then
					dismiss()
					return Enum.ContextActionResult.Sink
				end
				return Enum.ContextActionResult.Pass
			end,
			false,
			Enum.KeyCode.ButtonB
		)
	end

	local function startTimer(seconds: number)
		toastToken += 1
		local currentToken = toastToken
		toastEndsAt = os.clock() + seconds
		task.delay(seconds, function()
			if toastToken == currentToken then
				dismiss()
			end
		end)
	end

	-- A panel opened over the toast: hide it and pause its timer until the panel closes.
	local function suspend(isSuspended: boolean)
		if isSuspended then
			toastToken += 1
			toastRemaining = math.max(toastEndsAt - os.clock(), 0)
			card.Visible = false
			ContextActionService:UnbindAction(CLOSE_ACTION)
		else
			card.Visible = true
			bindClose()
			startTimer(math.max(toastRemaining, MIN_RESUME_SECONDS))
		end
	end

	local function show(day: number, coins: number, usedSaver: boolean)
		local totalDays = #Config.DailyRewards
		local safeDay = math.clamp(math.floor(day), 1, totalDays)

		title.Text = string.format("Day %d of %d %s", safeDay, totalDays, utf8.char(0x2713))
		coinsLabel.Text = "+" .. MegaPopMath.Commas(math.max(0, math.floor(coins))) .. " Coins!"
		saverLabel.Visible = usedSaver
		saverLabel.Text = if usedSaver then "Streak Saver kept your streak alive!" else ""
		local isDay7 = safeDay == totalDays
		day7Label.Visible = isDay7
		day7Label.Text = if isDay7 then "Streak Star hat + Guaranteed Mutation unlocked!" else ""
		local logins = numberAttribute("DailyLoginCount")
		local clamped, goalDays = DailyMath.GoalProgress(logins)
		local unlockedGoal = player:GetAttribute("DailyLastUnlockedGoal") == true
		-- Once the goal is claimed, only the unlock toast mentions it.
		goalLabel.Visible = unlockedGoal or player:GetAttribute("DailyGoalClaimed") ~= true
		goalLabel.Text = if unlockedGoal
			then "⭐ Exclusive " .. Config.DailyGoal.BabyId .. " unlocked! Check My Blobs!"
			else string.format(
				"⭐ %s goal: %d / %d",
				Config.DailyGoal.BabyId,
				clamped,
				goalDays
			)

		card.Visible = true
		bindClose()
		startTimer(TOAST_DURATION_SECONDS)
	end

	return show, suspend, function(): boolean
		return card.Visible
	end
end

function GiftBox.Init()
	if started then
		return
	end
	started = true

	task.spawn(function()
		local playerGui = Startup.Wait(player, "PlayerGui", "GiftBox")
		if not playerGui then
			return
		end
		local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "GiftBox")
		local claim = Startup.Wait(remotes, RemoteNames.ClaimDaily, "GiftBox")
		if not claim or not claim:IsA("RemoteEvent") then
			return
		end

		local showToast, suspendToast, isToastShowing = createToastController(playerGui)
		local activeBox: Model? = nil
		local lastBoxPosition: Vector3? = nil
		local lastBoxRemovedAt = 0
		local animateConnection: RBXScriptConnection? = nil
		local claimPending = false
		local lastClaimedId = numberAttribute("DailyClaimedId")

		local function destroyBox(withBurst: boolean)
			if animateConnection then
				animateConnection:Disconnect()
				animateConnection = nil
			end
			local box = activeBox
			activeBox = nil
			if box then
				local pos = if box.PrimaryPart then box.PrimaryPart.Position else nil
				if withBurst and pos then
					playSparkleBurst(pos)
					lastBoxPosition = nil
				elseif pos then
					lastBoxPosition = pos
					lastBoxRemovedAt = os.clock()
				end
				box:Destroy()
			elseif withBurst and lastBoxPosition and os.clock() - lastBoxRemovedAt < 1 then
				playSparkleBurst(lastBoxPosition)
				lastBoxPosition = nil
			end
		end

		local function shouldShowBox(): boolean
			return player:GetAttribute("TutorialDone") == true
				and player:GetAttribute("DailyReady") == true
				and numberAttribute("DailyStreak") == 0
		end

		local function requestClaim()
			if claimPending or player:GetAttribute("DailyReady") ~= true then
				return
			end
			claimPending = true
			claim:FireServer()
			task.delay(2, function()
				claimPending = false
			end)
		end

		local function syncBox()
			if not shouldShowBox() then
				destroyBox(false)
				return
			end
			if activeBox then
				return
			end
			local plot = findOwnedPlot()
			if not plot then
				return
			end
			local baseCFrame = computeBoxCFrame(plot)
			if not baseCFrame then
				return
			end

			local box = buildGiftBoxModel(baseCFrame * CFrame.new(0, DROP_HEIGHT, 0), requestClaim)
			activeBox = box
			local spawnedAt = os.clock()
			animateConnection = RunService.Heartbeat:Connect(function()
				if activeBox ~= box or not box.Parent then
					destroyBox(false)
					return
				end
				local elapsed = os.clock() - spawnedAt
				local dropAlpha = math.clamp(elapsed / DROP_SECONDS, 0, 1)
				local dropEase = 1 - (1 - dropAlpha) * (1 - dropAlpha)
				local dropY = (1 - dropEase) * DROP_HEIGHT
				local bobY = if dropAlpha >= 1
					then math.sin((elapsed - DROP_SECONDS) * 2.6) * 0.35
					else 0
				local spin = elapsed * 0.7
				box:PivotTo(baseCFrame * CFrame.new(0, dropY + bobY, 0) * CFrame.Angles(0, spin, 0))
			end)
		end

		player:GetAttributeChangedSignal("DailyReady"):Connect(function()
			if player:GetAttribute("DailyReady") ~= true then
				claimPending = false
			end
			syncBox()
		end)
		player:GetAttributeChangedSignal("TutorialDone"):Connect(syncBox)
		player:GetAttributeChangedSignal("DailyStreak"):Connect(syncBox)

		player:GetAttributeChangedSignal("DailyClaimedId"):Connect(function()
			local claimedId = numberAttribute("DailyClaimedId")
			if claimedId <= lastClaimedId then
				return
			end
			lastClaimedId = claimedId
			claimPending = false
			destroyBox(true)
			local day = numberAttribute("DailyLastClaimedDay")
			local coins = numberAttribute("DailyLastClaimedCoins")
			local usedSaver = player:GetAttribute("DailyUsedSaver") == true
			if day >= 1 then
				-- The toast waits its turn in the join popup queue.
				PopupQueue.Request("DailyGift", function()
					showToast(day, coins, usedSaver)
				end, isToastShowing, suspendToast)
			end
		end)

		syncBox()

		-- If TutorialDone and DailyReady arrive before the player's Blob replicates, retry until placed.
		while playerGui.Parent do
			if shouldShowBox() and not activeBox then
				syncBox()
			end
			task.wait(0.5)
		end
		destroyBox(false)
	end)
end

return table.freeze(GiftBox)
