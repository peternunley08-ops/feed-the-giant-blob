--!strict

local Startup = require(script.Parent.Startup)
local PlotSigns = require(script.Parent.PlotSigns)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local UiStyle = require(script.Parent.UiStyle)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local FeedMath = require(ReplicatedStorage.Shared.FeedMath)

local player = Players.LocalPlayer
local Tutorial = {}
local started = false
local firstPopStepsOver = false
local beganFirstPopGuide = false
local guide = Config.Tutorial
local STEP_ORDER = table.freeze({ Feed = 1, Pop = 2 })

-- Leave the first POP celebration on screen before letting queued cards open.
function Tutorial.BlocksPopups(): boolean
	return not firstPopStepsOver
		and (beganFirstPopGuide or player:GetAttribute("TutorialDone") ~= true)
end

-- Food is already equipped at spawn, so the tutorial starts straight at Feed -> Pop.
function Tutorial.Step(mass: number, goal: number): "Feed" | "Pop"
	return if mass >= goal then "Pop" else "Feed"
end

function Tutorial.FeedText(inRange: boolean, input: Enum.PreferredInput): string
	if not inRange then
		return "Walk closer to feed"
	end
	return if input == Enum.PreferredInput.Touch
		then "Tap THROW to feed"
		elseif input == Enum.PreferredInput.Gamepad then "Press RT to feed"
		else "Click your blob to feed"
end

function Tutorial.PopText(inRange: boolean, input: Enum.PreferredInput): string
	if inRange then
		return if input == Enum.PreferredInput.Touch
			then "FULL! Tap POP!"
			elseif input == Enum.PreferredInput.Gamepad then "FULL! Hold X to POP!"
			else "FULL! Hold E or click POP!"
	end
	return if input == Enum.PreferredInput.Touch
		then "FULL! Walk to the yellow POP pad!"
		else "FULL! Go to the yellow POP pad!"
end

local function findPlotPopPad(blob: Instance): BasePart?
	local plot = blob.Parent
	if not plot then
		return nil
	end
	for _, button in CollectionService:GetTagged("PopButton") do
		if button:IsA("BasePart") and button:IsDescendantOf(plot) then
			return button
		end
	end
	return nil
end

local function popPromptInRange(blob: Instance, root: BasePart): boolean
	if blob:GetAttribute("ReadyToPop") ~= true then
		return false
	end
	local pad = findPlotPopPad(blob)
	local prompt = pad and pad:FindFirstChild("BlobPopPrompt")
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled or not pad then
		return false
	end
	return (root.Position - pad.Position).Magnitude <= prompt.MaxActivationDistance
end

local function makeText(
	parent: Instance,
	value: string,
	minPx: number,
	maxPx: number,
	dark: boolean?
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = UiStyle.Font
	label.Text = value
	label.TextColor3 = if dark then UiStyle.Ink else Color3.new(1, 1, 1)
	label.TextStrokeColor3 = UiStyle.Ink
	label.TextStrokeTransparency = if dark then 1 else 0
	label.TextScaled = true
	label.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = minPx
	limit.MaxTextSize = maxPx
	limit.Parent = label
	label.Parent = parent
	return label
end

-- Big candy hint bar in TopBanners with a separate progress chip and Skip visible from step 1.
local function buildHintBar(onSkip: () -> ())
	local card = Instance.new("Frame")
	card.Name = "TutorialHint"
	card.LayoutOrder = 9
	card.Size = UDim2.new(1, 0, 0, guide.HintHeightPx)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	UiStyle.Round(card, 14)
	UiStyle.Outline(card)
	UiStyle.Gradient(card, "purple")

	local action = makeText(card, "", guide.HintMinTextPx, guide.HintMaxTextPx)
	action.Name = "Action"
	action.TextXAlignment = Enum.TextXAlignment.Left

	local purpose = makeText(card, "POP for coins", guide.HintMinTextPx, 18)
	purpose.Name = "Purpose"
	purpose.Position = UDim2.fromOffset(10, 4)
	purpose.TextXAlignment = Enum.TextXAlignment.Left

	local chip = Instance.new("Frame")
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Size = UDim2.fromOffset(guide.ChipWidthPx, 32)
	chip.BackgroundColor3 = Color3.new(1, 1, 1)
	UiStyle.Round(chip)
	UiStyle.Outline(chip)
	UiStyle.Gradient(chip, "gold")
	chip.Parent = card
	local chipText = makeText(chip, "", 14, 18, true)
	chipText.Position = UDim2.fromOffset(4, 2)
	chipText.Size = UDim2.new(1, -8, 1, -4)

	-- Skip only hides hints on this client; it grants nothing and sends nothing to the server.
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 0.5)
	skip.Position = UDim2.new(1, -6, 0.5, 0)
	skip.Size = UDim2.fromOffset(guide.SkipWidthPx, 44)
	skip.Text = "Skip"
	UiStyle.Candy(skip, "grey")
	skip.Activated:Connect(onSkip)
	skip.Parent = card

	local function setHint(
		text: string,
		progress: string?,
		showSkip: boolean,
		showPurpose: boolean?
	)
		purpose.Visible = showPurpose == true
		action.Text = text
		skip.Visible = showSkip
		chip.Visible = progress ~= nil
		if progress then
			chipText.Text = progress
		end
		local rightPad = 10 + (if showSkip then guide.SkipWidthPx + 6 else 0)
		if progress then
			chip.Position = UDim2.new(1, -rightPad, 0.5, 0)
			rightPad += guide.ChipWidthPx + 8
		end
		local actionTop = if showPurpose then 22 else 4
		action.Position = UDim2.fromOffset(10, actionTop)
		action.Size = UDim2.new(1, -(10 + rightPad), 1, -(actionTop + 4))
		purpose.Size = UDim2.new(1, -(10 + rightPad), 0, 18)
	end
	return card, setHint
end

-- Speech-bubble pointer anchored above (Down) or beside (Left) a target HUD button.
local function buildSpeechBubble(labelText: string, down: boolean, baseZ: number): Frame
	local bubble = Instance.new("Frame")
	bubble.Name = "TutorialBubble"
	bubble.Size = UDim2.fromOffset(guide.BubbleMaxWidthPx, guide.BubbleHeightPx)
	bubble.AnchorPoint = if down then Vector2.new(0.5, 1) else Vector2.new(0, 0.5)
	bubble.Position = if down then UDim2.new(0.5, 0, 0, -12) else UDim2.new(1, 12, 0.5, 0)
	bubble.BackgroundTransparency = 1
	bubble.Visible = false
	bubble.ZIndex = baseZ

	local tail = Instance.new("Frame")
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = if down then UDim2.fromScale(0.5, 1) else UDim2.fromScale(0, 0.5)
	tail.Size = UDim2.fromOffset(14, 14)
	tail.Rotation = 45
	tail.BackgroundColor3 = UiStyle.Cream
	tail.BorderSizePixel = 0
	tail.ZIndex = baseZ
	UiStyle.Outline(tail)
	tail.Parent = bubble

	local body = Instance.new("Frame")
	body.Size = UDim2.fromScale(1, 1)
	body.ZIndex = baseZ + 1
	UiStyle.Card(body)
	body.Parent = bubble
	local text = makeText(body, labelText, guide.HintMinTextPx, 20, true)
	text.Position = UDim2.fromOffset(8, 2)
	text.Size = UDim2.new(1, -16, 1, -4)
	text.ZIndex = baseZ + 2

	if not PopImpact.ReducedMotion() then
		local bobTo = if down
			then UDim2.new(0.5, 0, 0, -(12 + guide.BubbleBobPx))
			else UDim2.new(1, 12 + guide.BubbleBobPx, 0.5, 0)
		local info = TweenInfo.new(
			guide.BubbleBobSeconds,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			-1,
			true
		)
		TweenService:Create(bubble, info, { Position = bobTo }):Play()
	end
	return bubble
end

-- "GOAL COMPLETE!" celebration banner naming the next step (no client coin grants).
-- Lives in the TopBanners stack so it never covers the hint bar, Skip or the progress chip.
local function buildGoalBanner(banners: Frame)
	local card = Instance.new("Frame")
	card.Name = "TutorialGoalBanner"
	card.LayoutOrder = 8
	card.Size = UDim2.new(0.66, 0, 0, 68)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.Visible = false
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(264, 68)
	cap.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	UiStyle.Round(card, 16)
	UiStyle.Outline(card)
	UiStyle.Gradient(card, "gold")
	card.Parent = banners

	local heading = makeText(card, "★ GOAL COMPLETE!", 16, 22)
	heading.Position = UDim2.fromOffset(10, 4)
	heading.Size = UDim2.new(1, -20, 0, 32)
	local nextLine = makeText(card, "", 14, 18, true)
	nextLine.Position = UDim2.fromOffset(10, 36)
	nextLine.Size = UDim2.new(1, -20, 0, 26)

	local token = 0
	local function show(nextStepText: string, chimeNote: number)
		token += 1
		local current = token
		nextLine.Text = nextStepText
		card.Visible = true
		SoundFx.CoinDing(chimeNote)
		if PopImpact.ReducedMotion() then
			scale.Scale = 1
		else
			scale.Scale = 0.82
			local popInfo = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			TweenService:Create(scale, popInfo, { Scale = 1 }):Play()
		end
		task.delay(guide.GoalBannerSeconds, function()
			if current == token and card.Parent then
				card.Visible = false
			end
		end)
	end
	return card, show
end

-- Keep the first cue next to the target. Once the player feeds it, the meter takes over.
local function buildFeedTarget(mouth: BasePart): BillboardGui
	local marker = Instance.new("BillboardGui")
	marker.Name = "FirstFeedTarget"
	marker.Size = UDim2.fromOffset(guide.FeedTargetSize.X, guide.FeedTargetSize.Y)
	marker.StudsOffsetWorldSpace = guide.FeedTargetOffset
	marker.MaxDistance = Config.FeedRange
	marker.AlwaysOnTop = true
	local label = makeText(marker, "Feed me!", 16, 22)
	label.Size = UDim2.fromScale(1, 1)
	marker.Parent = mouth
	return marker
end

function Tutorial.Init()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local playerGui = Startup.Wait(player, "PlayerGui", "Tutorial")
		local gui = Startup.Wait(playerGui, "BlobHUD", "Tutorial")
		-- TutorialDone is nil until the profile loads; wait so veterans never enter the tutorial path.
		local loadDeadline = os.clock() + 20 -- same bound as Startup.Wait
		while player:GetAttribute("TutorialDone") == nil and os.clock() < loadDeadline do
			task.wait(0.1)
		end
		if
			not playerGui
			or not playerGui:IsA("PlayerGui")
			or not gui
			or player:GetAttribute("TutorialDone") ~= false
		then
			firstPopStepsOver = true
			return
		end

		beganFirstPopGuide = true
		local PopupQueue = require(script.Parent.PopupQueue)
		local banners = PopupQueue.TopBanners()
		local skipped = false
		local hintCard, setHint = buildHintBar(function()
			skipped = true
		end)
		local goalScreen, showGoalComplete = buildGoalBanner(banners)
		local throwBubble = buildSpeechBubble("Tap THROW!", true, 10)

		local from = Instance.new("Attachment")
		from.Parent = workspace.Terrain
		local target = Instance.new("Attachment")
		target.Parent = workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = target
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 222, 96))
		beam.LightEmission = 0.6
		beam.Width0 = guide.BeamWidth
		beam.Width1 = 0
		beam.Enabled = false
		beam.Parent = target

		local feedTarget: BillboardGui? = nil
		local lastStep = 0
		while player:GetAttribute("TutorialDone") ~= true and not skipped do
			local blob = PlotSigns.FindOwnPlot(player.UserId)
			local mouth = blob and blob:FindFirstChild("Mouth")
			local body = blob and blob:FindFirstChild("Body")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local goal = player:GetAttribute("PopMass") :: number?
			if
				blob
				and mouth
				and mouth:IsA("BasePart")
				and root
				and root:IsA("BasePart")
				and goal
				and player:GetAttribute("TutorialDone") ~= true
			then
				local mass = player:GetAttribute("Mass") :: number? or 0
				local step = Tutorial.Step(mass, goal)
				if mass == 0 and step == "Feed" then
					if not feedTarget or feedTarget.Parent ~= mouth then
						if feedTarget then
							feedTarget:Destroy()
						end
						feedTarget = buildFeedTarget(mouth)
					end
				elseif feedTarget then
					feedTarget:Destroy()
					feedTarget = nil
				end
				local stepIndex = STEP_ORDER[step]
				if lastStep > 0 and stepIndex > lastStep then
					showGoalComplete("Next: POP your blob!", stepIndex)
				end
				lastStep = math.max(lastStep, stepIndex)
				local popPad = if step == "Pop" then findPlotPopPad(blob) else nil
				local input = UserInputService.PreferredInput
				local inFeedRange = if body and body:IsA("BasePart")
					then FeedMath.NearBody(root.Position, body, Config.FeedRange)
					else (root.Position - mouth.Position).Magnitude <= Config.FeedRange
				if step == "Feed" then
					local tier = player:GetAttribute("Tier") :: number? or 1
					local prog =
						BlobMath.PopLabel(mass, tier, player:GetAttribute("BigBangs") :: number?)
					setHint(Tutorial.FeedText(inFeedRange, input), prog, true, true)
				else
					setHint(Tutorial.PopText(popPromptInRange(blob, root), input), nil, true)
				end

				local touchThrow = if step == "Feed"
						and inFeedRange
						and input == Enum.PreferredInput.Touch
						and not PopupQueue.IsTopPanelOpen()
					then playerGui:FindFirstChild("ThrowButton", true)
					else nil
				if touchThrow and touchThrow:IsA("GuiObject") and touchThrow.Visible then
					if throwBubble.Parent ~= touchThrow then
						throwBubble.Parent = touchThrow
					end
					throwBubble.Visible = true
				else
					throwBubble.Visible = false
				end

				from.WorldPosition = root.Position
				target.WorldPosition = if step == "Pop" and popPad
					then popPad.Position
					else mouth.Position
				beam.Enabled = step ~= "Pop" or (popPad ~= nil and not popPromptInRange(blob, root))
				hintCard.Parent = banners
			else
				hintCard.Parent = nil
				throwBubble.Visible = false
				beam.Enabled = false
			end
			task.wait(guide.RefreshSeconds)
		end

		from:Destroy()
		target:Destroy()
		throwBubble:Destroy()
		if feedTarget then
			feedTarget:Destroy()
		end
		if skipped then
			firstPopStepsOver = true
			-- shortcut: local-only, so the next visit shows the tutorial again until the first POP; add a rate-limited server remote if players ask.
			player:SetAttribute("TutorialDone", true)
			hintCard:Destroy()
			goalScreen:Destroy()
			return
		end

		local foodLevel = player:GetAttribute("FoodLevel") :: number? or 1
		local nextFood = Config.Foods[foodLevel + 1]
		showGoalComplete(
			if nextFood then "Next: Buy " .. nextFood.Id .. "!" else "You popped your blob!",
			3
		)
		task.delay(guide.GoalBannerSeconds, function()
			firstPopStepsOver = true
		end)
		local cash =
			Startup.Wait(Startup.Wait(player, "leaderstats", "Tutorial"), "Cash", "Tutorial")
		if
			nextFood
			and cash
			and cash:IsA("IntValue")
			and (player:GetAttribute("FoodLevel") :: number? or 1) <= foodLevel
		then
			local toggle = gui:FindFirstChild("UpgradesToggle", true)
			local baseZ = if toggle and toggle:IsA("GuiObject") then toggle.ZIndex + 6 else 10
			-- In a multi-column dock a side bubble would cover the neighbour (Babies), so point down from above.
			local dock = toggle and toggle.Parent
			local multiColumn = toggle ~= nil
				and toggle:IsA("GuiObject")
				and dock ~= nil
				and dock:IsA("GuiObject")
				and dock.AbsoluteSize.X > toggle.AbsoluteSize.X * 1.5
			local upgradeBubble =
				buildSpeechBubble("Buy " .. nextFood.Id .. "!", multiColumn, baseZ)
			if toggle and toggle:IsA("GuiObject") then
				upgradeBubble.Parent = toggle
			end
			local buyDeadline = os.clock() + guide.UpgradeTimeoutSeconds
			while
				os.clock() < buyDeadline
				and (player:GetAttribute("FoodLevel") :: number? or 1) <= foodLevel
			do
				local panel = gui:FindFirstChild("UpgradesPanel")
				local panelOpen = panel ~= nil and panel:IsA("GuiObject") and panel.Visible
				local canBuy = cash.Value >= nextFood.Cost
				upgradeBubble.Visible = not panelOpen and canBuy and upgradeBubble.Parent ~= nil
				if canBuy then
					setHint("Buy " .. nextFood.Id .. " in Upgrades!", nil, false)
				else
					setHint(
						"Earn coins for " .. nextFood.Id .. "!",
						string.format("%d/%d", cash.Value, nextFood.Cost),
						false
					)
				end
				hintCard.Parent = if panelOpen then nil else banners
				task.wait(0.25)
			end
			upgradeBubble:Destroy()
			if (player:GetAttribute("FoodLevel") :: number? or 1) > foodLevel then
				showGoalComplete("Nice upgrade!", 4)
			end
		end

		hintCard:Destroy()
		task.delay(guide.GoalBannerSeconds + 0.3, function()
			if goalScreen.Parent then
				goalScreen:Destroy()
			end
		end)
	end)
end

return table.freeze(Tutorial)
