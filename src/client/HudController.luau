--!strict

local Startup = require(script.Parent.Startup)
local CoinCounter = require(script.Parent.Dopamine.CoinCounter)
local Pressure = require(script.Parent.Dopamine.Pressure)
local UiStyle = require(script.Parent.UiStyle)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyMath = require(ReplicatedStorage.Shared.DailyMath)
local NewYearMath = require(ReplicatedStorage.Shared.NewYearMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

local player = Players.LocalPlayer
local HudController = {}

function HudController.FindBlob(owner: Player): BasePart?
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		if blob and blob:GetAttribute("OwnerUserId") == owner.UserId then
			local body = blob:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				return body
			end
		end
	end
	return nil
end

local function findPlotPopPad(blob: Instance?): BasePart?
	local plot = blob and blob.Parent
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

local function findAvailablePopPrompt(blob: Instance?, root: Instance?): ProximityPrompt?
	if not blob or blob:GetAttribute("ReadyToPop") ~= true then
		return nil
	end
	local plot = blob.Parent
	if not plot or not root or not root:IsA("BasePart") then
		return nil
	end

	local pad = findPlotPopPad(blob)
	local prompt = pad and pad:FindFirstChild("BlobPopPrompt")
	if
		prompt
		and prompt:IsA("ProximityPrompt")
		and prompt.Enabled
		and pad
		and (root.Position - pad.Position).Magnitude <= prompt.MaxActivationDistance
	then
		return prompt
	end
	return nil
end

function HudController.Label(parent: Instance, text: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = Color3.fromRGB(30, 24, 56)
	label.TextStrokeTransparency = 0.35
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = parent
	return label
end

-- Left-side toggles live in their own ScreenGuis; restyle them as one candy rail.
local RAIL_BUTTONS: { [string]: string } =
	{ Wardrobe = "purple", Shouts = "blue", BabiesUI = "pink" }

local function styleRail(playerGui: PlayerGui)
	local function restyle(item: Instance)
		local kind = item.Parent and RAIL_BUTTONS[item.Parent.Name]
		if kind and item:IsA("TextButton") and item.Parent:IsA("ScreenGui") then
			UiStyle.Candy(item, kind)
		end
	end
	playerGui.DescendantAdded:Connect(restyle)
	for _, item in playerGui:GetDescendants() do
		restyle(item)
	end
end

local function showDailyButton(stack: Frame)
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "HudController")
	local claim = Startup.Wait(remotes, RemoteNames.ClaimDaily, "HudController")
	if not claim or not claim:IsA("RemoteEvent") then
		return
	end

	local button = Instance.new("TextButton")
	button.Name = "DailyButton"
	button.LayoutOrder = 12
	button.Size = UDim2.fromOffset(96, 44)
	UiStyle.Candy(button, "gold")

	local function updateButton()
		local nextReward = player:GetAttribute("DailyNextReward")
		local amount: number? = nil
		if
			typeof(nextReward) == "number"
			and nextReward == nextReward
			and nextReward > 0
			and nextReward < math.huge
		then
			amount = math.floor(nextReward)
		else
			local streak = player:GetAttribute("DailyStreak")
			if typeof(streak) == "number" and streak == streak and streak % 1 == 0 then
				local nextDay = streak % #Config.DailyRewards + 1
				local tier = player:GetAttribute("Tier")
				local safeTier = if typeof(tier) == "number" then tier else 1
				amount = DailyMath.ScaledReward(Config.DailyRewards[nextDay], safeTier)
					* NewYearMath.GiftMultiplier(workspace:GetServerTimeNow())
			end
		end
		if amount then
			local reward = string.format("%.0f", amount)
			local groupedReward = reward:reverse():gsub("(%d%d%d)", "%1,"):gsub(",$", "")
			button.Text = "Daily " .. groupedReward:reverse()
		else
			button.Text = "Daily"
		end
		button.Visible = player:GetAttribute("TutorialDone") == true
			and player:GetAttribute("DailyReady") == true
	end
	player:GetAttributeChangedSignal("TutorialDone"):Connect(updateButton)
	player:GetAttributeChangedSignal("DailyReady"):Connect(updateButton)
	player:GetAttributeChangedSignal("DailyStreak"):Connect(updateButton)
	player:GetAttributeChangedSignal("DailyNextReward"):Connect(updateButton)
	player:GetAttributeChangedSignal("Tier"):Connect(updateButton)
	updateButton()
	local lastClaimAt = -math.huge
	button.Activated:Connect(function()
		if os.clock() - lastClaimAt < 0.5 then
			return
		end
		lastClaimAt = os.clock()
		claim:FireServer()
	end)
	button.Parent = stack
end

local function showPopsLeaderboard(gui: ScreenGui, background: Color3)
	local panel = Instance.new("Frame")
	panel.Name = "PopsLeaderboard"
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Position = UDim2.fromOffset(8, 86)
	panel.Size = UDim2.new(0.28, 0, 0, 18 * (Config.LeaderboardHudRows + 1))
	panel.BackgroundColor3 = background
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(160, math.huge)
	limit.Parent = panel
	local function fitSidebar()
		panel.Visible = gui.AbsoluteSize.X >= 760
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitSidebar)
	fitSidebar()

	local heading = HudController.Label(panel, "Pops  Coins  Bangs")
	heading.Size = UDim2.new(1, -8, 0, 18)
	heading.Position = UDim2.fromOffset(4, 0)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextScaled = false
	heading.TextSize = 12

	local rows: { TextLabel } = {}
	for index = 1, Config.LeaderboardHudRows do
		local row = HudController.Label(panel, "")
		row.Position = UDim2.fromOffset(4, 18 * index)
		row.Size = UDim2.new(1, -8, 0, 18)
		row.TextScaled = true
		row.TextSize = 12
		row.TextTruncate = Enum.TextTruncate.AtEnd
		row.TextXAlignment = Enum.TextXAlignment.Left
		local textSizeConstraint = Instance.new("UITextSizeConstraint")
		textSizeConstraint.MaxTextSize = 12
		textSizeConstraint.MinTextSize = 12
		textSizeConstraint.Parent = row
		rows[index] = row
	end

	task.spawn(function()
		while gui.Parent do
			local standings: { { name: string, displayName: string, pops: number, coins: number, bigBangs: number } } =
				{}
			for _, member in Players:GetPlayers() do
				local pops = member:GetAttribute("Pops")
				local bigBangs = member:GetAttribute("BigBangs")
				local stats = member:FindFirstChild("leaderstats")
				local cash = stats and stats:FindFirstChild("Cash")
				if typeof(pops) == "number" then
					table.insert(standings, {
						name = member.Name,
						displayName = if member.DisplayName == ""
							then member.Name
							else member.DisplayName,
						pops = pops,
						coins = if cash and cash:IsA("IntValue") then cash.Value else 0,
						bigBangs = if typeof(bigBangs) == "number" then bigBangs else 0,
					})
				end
			end
			table.sort(standings, function(a, b)
				return a.pops > b.pops or (a.pops == b.pops and a.name < b.name)
			end)
			local playerRank = 0
			for rank, entry in standings do
				if entry.name == player.Name then
					playerRank = rank
					break
				end
			end
			for index, row in rows do
				local rank = if index == #rows and playerRank > #rows then playerRank else index
				local entry = standings[rank]
				row.Text = if entry
					then string.format(
						"%d  %d  %d  #%d %s",
						entry.pops,
						entry.coins,
						entry.bigBangs,
						rank,
						entry.displayName
					)
					else ""
				row.TextColor3 = if entry and entry.name == player.Name
					then Color3.fromRGB(255, 211, 65)
					else Color3.new(1, 1, 1)
			end
			task.wait(Config.LeaderboardPollSeconds)
		end
	end)
end

function HudController.Init()
	local playerGui = Startup.Wait(player, "PlayerGui", "HudController")
	if not playerGui or not playerGui:IsA("PlayerGui") then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BlobHUD"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 6)
	bar.Size = UDim2.new(0.92, 0, 0, 36)
	bar.BackgroundColor3 = Color3.fromRGB(30, 24, 56) -- the HUD's ink; the pills below draw the bar
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(400, 36)
	limit.Parent = bar

	local banners = require(script.Parent.PopupQueue).TopBanners()
	showPopsLeaderboard(gui, bar.BackgroundColor3)
	styleRail(playerGui)
	task.spawn(showDailyButton, banners)
	task.spawn(require(script.Parent.CodesUI).Init, gui)

	local snackStorm = HudController.Label(banners, "")
	snackStorm.Name = "SnackStorm"
	snackStorm.LayoutOrder = 23
	snackStorm.Size = UDim2.fromOffset(96, 16)
	snackStorm.TextScaled = false
	snackStorm.TextSize = 12
	snackStorm.TextXAlignment = Enum.TextXAlignment.Left
	local snackPadding = Instance.new("UIPadding")
	snackPadding.PaddingLeft = UDim.new(0, 4)
	snackPadding.Parent = snackStorm
	snackStorm.BackgroundColor3 = bar.BackgroundColor3
	snackStorm.BackgroundTransparency = 0.1
	snackStorm.BorderSizePixel = 0
	snackStorm.TextScaled = false
	snackStorm.TextSize = 12
	snackStorm.Visible = false

	local coinPill = Instance.new("Frame")
	coinPill.Name = "CoinPill"
	coinPill.Size = UDim2.fromScale(0.37, 1)
	coinPill.BackgroundColor3 = Color3.new(1, 1, 1)
	coinPill.Parent = bar
	UiStyle.Round(coinPill)
	UiStyle.Outline(coinPill)
	UiStyle.Gradient(coinPill, "gold")

	local function pillText(text: string, size: UDim2, position: UDim2): TextLabel
		local label = HudController.Label(coinPill, text)
		label.Font = UiStyle.Font
		label.TextColor3 = UiStyle.Ink
		label.TextStrokeTransparency = 1
		label.Size = size
		label.Position = position
		return label
	end
	local coins = pillText("Coins  ...", UDim2.fromScale(0.9, 0.46), UDim2.fromScale(0.05, 0.04))
	local foodName = pillText("", UDim2.fromScale(0.9, 0.38), UDim2.fromScale(0.05, 0.54))
	foodName.Name = "FoodName"

	local function updateFoodName()
		local level = player:GetAttribute("FoodLevel")
		local food = if typeof(level) == "number" then Config.Foods[level] else nil
		foodName.Text = (food or Config.Foods[1]).Id
	end
	player:GetAttributeChangedSignal("FoodLevel"):Connect(updateFoodName)
	updateFoodName()

	local meter = Instance.new("Frame")
	meter.Position = UDim2.fromScale(0.41, 0)
	meter.Size = UDim2.fromScale(0.57, 1)
	meter.BackgroundColor3 = UiStyle.Ink
	meter.ClipsDescendants = true
	meter.Parent = bar
	UiStyle.Round(meter)
	UiStyle.Outline(meter)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = meter
	UiStyle.Round(fill)
	local fillGradient = UiStyle.Gradient(fill, "popFill")
	local updatePressure = Pressure.Meter(fill)
	local stripes = fill:FindFirstChild("PressureStripes")
	if stripes and stripes:IsA("GuiObject") then
		UiStyle.Round(stripes) -- keep the burst stripes inside the rounded fill
	end
	local caption = HudController.Label(meter, "")
	caption.Font = UiStyle.Font
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Position = UDim2.fromScale(0.5, 0.5)
	caption.Size = UDim2.fromScale(0.85, 0.64)
	caption.TextStrokeColor3 = Color3.fromRGB(30, 24, 56)
	caption.TextStrokeTransparency = 1
	local pulseScale = Instance.new("UIScale")
	pulseScale.Parent = caption
	local pulse = TweenService:Create(
		pulseScale,
		TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.14 }
	)

	local popButton = Instance.new("TextButton")
	popButton.Name = "PopMeterButton"
	popButton.Size = UDim2.fromScale(1, 1)
	popButton.BackgroundTransparency = 1
	popButton.Text = ""
	popButton.AutoButtonColor = false
	popButton.ZIndex = 2
	popButton.Visible = false
	popButton.Parent = bar
	local isPopHolding = false
	local function requestPop()
		if isPopHolding then
			return
		end
		local body = HudController.FindBlob(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local prompt = findAvailablePopPrompt(body and body.Parent, root)
		if not prompt then
			return
		end
		local began = pcall(function()
			prompt:InputHoldBegin()
		end)
		if not began then
			return
		end
		isPopHolding = true
		-- Give the prompt's hold update time to dispatch Triggered.
		task.delay(prompt.HoldDuration + Config.PopPromptHoldGraceSeconds, function()
			isPopHolding = false
			if prompt.Parent then
				pcall(function()
					prompt:InputHoldEnd()
				end)
			end
		end)
	end
	popButton.Activated:Connect(requestPop)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BlobPopBillboard"
	billboard.ResetOnSpawn = false
	billboard.Active = true
	billboard.Size = UDim2.fromOffset(156, 29)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 0
	billboard.Parent = playerGui
	local worldText = HudController.Label(billboard, "")
	worldText.Size = UDim2.new(1, -8, 0, 23)
	worldText.Position = UDim2.fromOffset(4, 0)
	worldText.TextScaled = false
	worldText.TextSize = 13
	worldText.BackgroundColor3 = bar.BackgroundColor3
	worldText.BackgroundTransparency = 0.1
	local worldPop = Instance.new("TextButton")
	worldPop.Size = UDim2.fromScale(1, 1)
	worldPop.BackgroundTransparency = 1
	worldPop.Text = ""
	worldPop.Visible = false
	worldPop.ZIndex = 2
	worldPop.Parent = billboard
	worldPop.Activated:Connect(requestPop)

	local padBillboard = Instance.new("BillboardGui")
	padBillboard.Name = "PopPadBillboard"
	padBillboard.ResetOnSpawn = false
	padBillboard.Size = UDim2.fromOffset(180, 38)
	padBillboard.AlwaysOnTop = true
	padBillboard.Active = true
	padBillboard.Enabled = false
	padBillboard.Parent = playerGui
	local padPop = worldPop:Clone()
	padPop.Visible = true
	padPop.Text = "Hold E / tap to POP!"
	padPop.Font = Enum.Font.GothamBold
	padPop.TextSize = 15
	padPop.TextColor3 = bar.BackgroundColor3
	padPop.TextStrokeColor3 = Color3.fromRGB(30, 24, 56)
	padPop.TextStrokeTransparency = 0.35
	padPop.BackgroundColor3 = Color3.fromRGB(255, 211, 65)
	padPop.BackgroundTransparency = 0
	padPop.Parent = padBillboard
	padPop.Activated:Connect(requestPop)

	local worldMeter = Instance.new("Frame")
	worldMeter.Position = UDim2.fromOffset(0, 24)
	worldMeter.Size = UDim2.new(1, 0, 0, 5)
	worldMeter.BackgroundColor3 = meter.BackgroundColor3
	worldMeter.BorderSizePixel = 0
	worldMeter.Parent = billboard
	local worldFill = Instance.new("Frame")
	worldFill.Size = UDim2.fromScale(0, 1)
	worldFill.BackgroundColor3 = Color3.fromRGB(183, 130, 255)
	worldFill.BorderSizePixel = 0
	worldFill.Parent = worldMeter

	task.spawn(function()
		local cash = Startup.Wait(
			Startup.Wait(player, "leaderstats", "HudController"),
			"Cash",
			"HudController"
		)
		if not cash or not cash:IsA("IntValue") then
			return
		end
		CoinCounter.Bind(coins, cash)
	end)

	local popMarker = HudController.Label(banners, "POP")
	popMarker.Name = "PopDirection"
	popMarker.LayoutOrder = 11
	popMarker.Size = UDim2.fromOffset(76, 24)
	popMarker.BackgroundColor3 = bar.BackgroundColor3
	popMarker.BackgroundTransparency = 0.1
	popMarker.BorderSizePixel = 0
	popMarker.TextScaled = false
	popMarker.TextSize = 13
	popMarker.TextColor3 = Color3.fromRGB(255, 211, 65)
	popMarker.TextXAlignment = Enum.TextXAlignment.Right
	popMarker.Visible = false
	local padding = Instance.new("UIPadding")
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = popMarker

	local popArrow = HudController.Label(popMarker, utf8.char(0x25B2))
	popArrow.Position = UDim2.fromOffset(5, 2)
	popArrow.Size = UDim2.fromOffset(20, 20)
	popArrow.TextScaled = false
	popArrow.TextSize = 14

	local lastPops = player:GetAttribute("Pops")
	local tierAnnouncementEndsAt = 0
	local wasReady = false
	task.spawn(function()
		while gui.Parent do
			local endsAt = player:GetAttribute("SnackStormEndsAt")
			local remainingSeconds = if typeof(endsAt) == "number"
				then math.ceil(endsAt - workspace:GetServerTimeNow())
				else 0
			if remainingSeconds > 0 then
				snackStorm.Text = string.format("Snack %ds", remainingSeconds)
			end
			snackStorm.Visible = remainingSeconds > 0

			local body = HudController.FindBlob(player)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local camera = workspace.CurrentCamera
			local blob = body and body.Parent
			local ready = blob ~= nil and blob:GetAttribute("ReadyToPop") == true
			local prompt = findAvailablePopPrompt(blob, root)
			popButton.Visible = prompt ~= nil
			worldPop.Visible = ready
			billboard.Active = ready
			local pad = prompt and prompt.Parent
			if prompt and pad and pad:IsA("BasePart") then
				padBillboard.Adornee = pad
				padBillboard.StudsOffsetWorldSpace = Vector3.yAxis * (pad.Size.Y / 2 + 3)
				padPop.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
					then "Hold X to POP!"
					else prompt.ActionText
			end
			padBillboard.Enabled = prompt ~= nil

			local rootPart = if root and root:IsA("BasePart") then root else nil
			local showPlotLabel = body ~= nil
				and rootPart ~= nil
				and not ready
				and (body.Position - rootPart.Position).Magnitude > Config.FeedRange

			local popPad = if ready and not popButton.Visible then findPlotPopPad(blob) else nil
			popMarker.Visible = popPad ~= nil and rootPart ~= nil and camera ~= nil
			if popPad and rootPart and camera then
				local offset = popPad.Position - rootPart.Position
				local right = camera.CFrame.RightVector
				local forward = Vector3.new(right.Z, 0, -right.X)
				popArrow.Rotation = math.deg(math.atan2(offset:Dot(right), offset:Dot(forward)))
			end
			local mass = player:GetAttribute("Mass") :: number? or 0
			local target = player:GetAttribute("PopMass") :: number? or 1
			local progress = math.clamp(mass / math.max(target, 1), 0, 1)
			local nearBurst = Pressure.Amount(progress) ~= nil
			updatePressure(nearBurst and not ready)
			local tierNow = player:GetAttribute("Tier") :: number? or 1
			local barLabel =
				BlobMath.PopLabel(mass, tierNow, player:GetAttribute("BigBangs") :: number?)
			if popButton.Visible then
				caption.Text = if UserInputService.TouchEnabled
					then "Tap to POP!"
					else "Click to POP!"
			else
				caption.Text = if ready
					then "FULL - POP ME!"
					elseif nearBurst then "About to burst!  " .. barLabel
					else "POP  " .. barLabel
			end
			caption.TextColor3 = if ready then Color3.fromRGB(255, 211, 65) else Color3.new(1, 1, 1)
			caption.TextStrokeTransparency = if ready then 0 else 0.25
			fill.Size = UDim2.fromScale(progress, 1)
			billboard.Adornee = body
			if body then
				billboard.StudsOffsetWorldSpace = Vector3.yAxis * (body.Size.Y / 2 + 2)
			end
			local pops = player:GetAttribute("Pops")
			local now = os.clock()
			if typeof(pops) == "number" and typeof(lastPops) == "number" and pops > lastPops then
				tierAnnouncementEndsAt = now + 1.5
			end
			lastPops = pops
			local tierName = if now < tierAnnouncementEndsAt
					and typeof(tierNow) == "number"
				then Config.BlobTiers[tierNow]
				else nil
			worldText.Text = if showPlotLabel then "Your plot" else tierName or caption.Text
			worldText.TextColor3 = if ready and tierName == nil
				then Color3.fromRGB(255, 211, 65)
				else Color3.new(1, 1, 1)
			worldFill.Size = UDim2.fromScale(progress, 1)
			if ready ~= wasReady then
				wasReady = ready
				UiStyle.SetGradient(fillGradient, if ready then "gold" else "popFill")
				worldFill.BackgroundColor3 = if ready
					then Color3.fromRGB(255, 211, 65)
					else Color3.fromRGB(183, 130, 255)
				if ready then
					pulse:Play()
				else
					pulse:Cancel()
					pulseScale.Scale = 1
				end
			end
			task.wait(0.1)
		end
	end)
end

return table.freeze(HudController)
