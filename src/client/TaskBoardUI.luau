--!strict
-- Daily Task Board panel + compact right-side active goal tracker (issue #298).
-- Display only: the server tracks all progress and pays every reward via ClaimTask.
-- While the starter chain (issue #363) runs, the tracker shows its current step instead.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local TaskBoardMath = require(ReplicatedStorage.Shared.TaskBoardMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

type TaskRowData = {
	id: string,
	title: string,
	goal: string,
	progress: number,
	target: number,
	coins: number,
	claimed: boolean,
}

type ChainData = TaskRowData & { step: number, total: number }

type BoardPayload = {
	chain: ChainData?,
	day: number,
	resetAt: number,
	bonusClaimed: boolean,
	bonusReady: boolean,
	doneCount: number,
	activeIndex: number?,
	tasks: { TaskRowData },
}

type RowView = {
	card: Frame,
	scale: UIScale,
	title: TextLabel,
	goal: TextLabel,
	fill: Frame,
	fillGrad: UIGradient,
	count: TextLabel,
	button: TextButton,
	taskId: string?,
	claimable: boolean,
}

local player = Players.LocalPlayer
local TaskBoardUI = {}
local SUB_INK = Color3.fromRGB(88, 70, 122)
local BAR_BG = Color3.fromRGB(54, 39, 86)
local BONUS_TINT = Color3.fromRGB(255, 244, 206)

local function popBounce(scale: UIScale)
	if PopImpact.ReducedMotion() then
		return
	end
	scale.Scale = 1.07
	TweenService:Create(
		scale,
		TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

local function makeProgressBar(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	zIndex: number
): (Frame, UIGradient, TextLabel)
	local track = Instance.new("Frame")
	track.Position = position
	track.Size = size
	track.BackgroundColor3 = BAR_BG
	track.ClipsDescendants = true
	track.ZIndex = zIndex
	UiStyle.Round(track)
	UiStyle.Outline(track).Thickness = 2
	track.Parent = parent

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = zIndex + 1
	UiStyle.Round(fill)
	local grad = UiStyle.Gradient(fill, "popFill")
	fill.Parent = track

	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = UiStyle.Font
	text.TextSize = 14
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = UiStyle.Ink
	text.TextStrokeTransparency = 0
	text.Text = "0 / 0"
	text.ZIndex = zIndex + 2
	text.Parent = track
	return fill, grad, text
end

local function makeTaskRow(parent: Instance, order: number, onClaim: (string) -> ()): RowView
	local card = Instance.new("Frame")
	card.Name = "TaskRow" .. order
	card.Size = UDim2.new(1, 0, 0, 82)
	card.LayoutOrder = order
	card.ZIndex = 4
	UiStyle.Card(card)
	card.Parent = parent

	local scale = Instance.new("UIScale")
	scale.Parent = card

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(10, 6)
	title.Size = UDim2.new(1, -118, 0, 22)
	title.BackgroundTransparency = 1
	title.Font = UiStyle.Font
	title.TextSize = 17
	title.TextColor3 = UiStyle.Ink
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 5
	title.Parent = card

	local goal = Instance.new("TextLabel")
	goal.Position = UDim2.fromOffset(10, 28)
	goal.Size = UDim2.new(1, -118, 0, 18)
	goal.BackgroundTransparency = 1
	goal.Font = Enum.Font.GothamBold
	goal.TextSize = 14
	goal.TextColor3 = SUB_INK
	goal.TextXAlignment = Enum.TextXAlignment.Left
	goal.TextTruncate = Enum.TextTruncate.AtEnd
	goal.ZIndex = 5
	goal.Parent = card

	local fill, fillGrad, count =
		makeProgressBar(card, UDim2.fromOffset(10, 52), UDim2.new(1, -118, 0, 22), 5)

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -8, 0.5, 0)
	button.Size = UDim2.fromOffset(96, 50)
	button.Text = ""
	button.ZIndex = 5
	UiStyle.Candy(button, "gold")
	button.Parent = card

	local view: RowView = {
		card = card,
		scale = scale,
		title = title,
		goal = goal,
		fill = fill,
		fillGrad = fillGrad,
		count = count,
		button = button,
		taskId = nil,
		claimable = false,
	}
	button.Activated:Connect(function()
		if view.claimable and view.taskId then
			onClaim(view.taskId)
		end
	end)
	return view
end

local function readPayload(): BoardPayload?
	local raw = player:GetAttribute("TaskBoardJson")
	if typeof(raw) ~= "string" then
		return nil
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(decoded) ~= "table" or typeof(decoded.tasks) ~= "table" then
		return nil
	end
	return decoded :: BoardPayload
end

function TaskBoardUI.Init()
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "TaskBoardUI")
	local claimRemote = remotes and Startup.Wait(remotes, RemoteNames.ClaimTask, "TaskBoardUI")
	if not claimRemote or not claimRemote:IsA("RemoteEvent") then
		return
	end
	local panel, toggle = StoreUI.CreatePanel("Tasks", "blue")
	if not panel or not toggle then
		return
	end
	panel.Selectable = false
	local limit = panel:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(430, 460)
	end
	if not UserInputService.TouchEnabled then
		panel.Position = UDim2.new(0.5, 0, 0, 56)
		panel.Size = UDim2.new(0.92, 0, 0.8, -56)
	end
	local header = panel:FindFirstChild("Header")
	local headerTitle = header and header:FindFirstChild("Title")
	if headerTitle and headerTitle:IsA("TextLabel") then
		headerTitle.Text = "Daily Tasks"
	end

	-- Real UTC reset countdown strip under the header.
	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "ResetTimer"
	timerLabel.Size = UDim2.new(1, 0, 0, 24)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = UiStyle.Font
	timerLabel.TextSize = 15
	timerLabel.TextColor3 = SUB_INK
	timerLabel.Text = "Resets soon"
	timerLabel.LayoutOrder = 0
	timerLabel.ZIndex = 4
	timerLabel.Parent = panel

	local lastClaimAt = -math.huge
	local function sendClaim(id: string)
		if os.clock() - lastClaimAt < 0.45 then
			return
		end
		lastClaimAt = os.clock()
		claimRemote:FireServer(id)
	end

	local rows: { RowView } = {}
	for index = 1, Config.TaskBoard.Count do
		rows[index] = makeTaskRow(panel, index, sendClaim)
	end

	-- Bonus free egg banner below the 3 task rows.
	local bonusCard = Instance.new("Frame")
	bonusCard.Name = "BonusCard"
	bonusCard.Size = UDim2.new(1, 0, 0, 74)
	bonusCard.LayoutOrder = Config.TaskBoard.Count + 1
	bonusCard.ZIndex = 4
	UiStyle.Card(bonusCard)
	bonusCard.BackgroundColor3 = BONUS_TINT
	bonusCard.Parent = panel
	local bonusScale = Instance.new("UIScale")
	bonusScale.Parent = bonusCard

	local bonusTitle = Instance.new("TextLabel")
	bonusTitle.Position = UDim2.fromOffset(10, 8)
	bonusTitle.Size = UDim2.new(1, -124, 0, 24)
	bonusTitle.BackgroundTransparency = 1
	bonusTitle.Font = UiStyle.Font
	bonusTitle.TextSize = 17
	bonusTitle.TextColor3 = UiStyle.Ink
	bonusTitle.TextXAlignment = Enum.TextXAlignment.Left
	bonusTitle.Text = "🥚 All 3 Tasks = Free Egg!"
	bonusTitle.ZIndex = 5
	bonusTitle.Parent = bonusCard

	local bonusStatus = Instance.new("TextLabel")
	bonusStatus.Position = UDim2.fromOffset(10, 36)
	bonusStatus.Size = UDim2.new(1, -124, 0, 22)
	bonusStatus.BackgroundTransparency = 1
	bonusStatus.Font = Enum.Font.GothamBold
	bonusStatus.TextSize = 14
	bonusStatus.TextColor3 = SUB_INK
	bonusStatus.TextXAlignment = Enum.TextXAlignment.Left
	bonusStatus.Text = "0 / 3 done"
	bonusStatus.ZIndex = 5
	bonusStatus.Parent = bonusCard

	local bonusButton = Instance.new("TextButton")
	bonusButton.AnchorPoint = Vector2.new(1, 0.5)
	bonusButton.Position = UDim2.new(1, -8, 0.5, 0)
	bonusButton.Size = UDim2.fromOffset(104, 48)
	bonusButton.Text = "0 / 3"
	bonusButton.ZIndex = 5
	UiStyle.Candy(bonusButton, "grey")
	bonusButton.Parent = bonusCard

	local bonusCanClaim = false
	bonusButton.Activated:Connect(function()
		if bonusCanClaim then
			sendClaim("bonus")
		end
	end)

	local feedback = Instance.new("TextLabel")
	feedback.Name = "Feedback"
	feedback.Size = UDim2.new(1, 0, 0, 36)
	feedback.BackgroundColor3 = UiStyle.Ink
	feedback.TextColor3 = Color3.new(1, 1, 1)
	feedback.Font = Enum.Font.GothamBold
	feedback.TextSize = 14
	feedback.TextWrapped = true
	feedback.LayoutOrder = Config.TaskBoard.Count + 2
	feedback.ZIndex = 4
	feedback.Visible = false
	UiStyle.Round(feedback, 10)
	feedback.Parent = panel

	local tracker = Instance.new("TextButton")
	tracker.Name = "ActiveTaskTracker"
	tracker.Text = ""
	tracker.AutoButtonColor = false
	tracker.BackgroundColor3 = UiStyle.Ink
	tracker.BackgroundTransparency = 0
	tracker.BorderSizePixel = 0
	tracker.ClipsDescendants = true
	tracker.Visible = false
	tracker.ZIndex = 4
	UiStyle.Round(tracker)
	UiStyle.Outline(tracker)
	UiStyle.Bounce(tracker)
	local trackerGui = panel.Parent :: ScreenGui
	tracker.Parent = trackerGui
	UiStyle.BindRightHud(trackerGui, tracker, "tracker")
	local trackerScale = tracker:FindFirstChild("PressScale") :: UIScale

	local trackerFill = Instance.new("Frame")
	trackerFill.Size = UDim2.fromScale(0, 1)
	trackerFill.BackgroundColor3 = Color3.new(1, 1, 1)
	trackerFill.BorderSizePixel = 0
	trackerFill.ZIndex = 5
	UiStyle.Round(trackerFill)
	local trackerGrad = UiStyle.Gradient(trackerFill, "blue")
	trackerFill.Parent = tracker

	local trackerText = Instance.new("TextLabel")
	trackerText.Name = "QuestTitle"
	trackerText.Position = UDim2.fromOffset(10, 2)
	trackerText.Size = UDim2.new(1, -20, 0.52, -2)
	trackerText.BackgroundTransparency = 1
	trackerText.Font = UiStyle.Font
	trackerText.TextScaled = true
	trackerText.TextTruncate = Enum.TextTruncate.AtEnd
	trackerText.TextColor3 = Color3.new(1, 1, 1)
	trackerText.TextStrokeColor3 = UiStyle.Ink
	trackerText.TextStrokeTransparency = 0
	trackerText.ZIndex = 6
	local trackerTitleLimit = Instance.new("UITextSizeConstraint")
	trackerTitleLimit.MaxTextSize = UiStyle.Px(13)
	trackerTitleLimit.MinTextSize = 9
	trackerTitleLimit.Parent = trackerText
	trackerText.Parent = tracker

	local trackerCount = Instance.new("TextLabel")
	trackerCount.Name = "QuestProgress"
	trackerCount.Position = UDim2.new(0, 10, 0.5, 0)
	trackerCount.Size = UDim2.new(1, -20, 0.48, -2)
	trackerCount.BackgroundTransparency = 1
	trackerCount.Font = UiStyle.Font
	trackerCount.TextScaled = true
	trackerCount.TextTruncate = Enum.TextTruncate.AtEnd
	trackerCount.TextColor3 = Color3.new(1, 1, 1)
	trackerCount.TextStrokeColor3 = UiStyle.Ink
	trackerCount.TextStrokeTransparency = 0
	trackerCount.Text = "0 / 0"
	trackerCount.ZIndex = 6
	local trackerCountLimit = Instance.new("UITextSizeConstraint")
	trackerCountLimit.MaxTextSize = UiStyle.Px(12)
	trackerCountLimit.MinTextSize = 9
	trackerCountLimit.Parent = trackerCount
	trackerCount.Parent = tracker

	tracker.Activated:Connect(function()
		if not panel.Visible then
			-- Same sibling rule as StoreUI's toggle: one HUD panel open at a time.
			local hud = panel.Parent
			for _, sibling in if hud then hud:GetChildren() else {} do
				if
					sibling ~= panel
					and (
						sibling:IsA("ScrollingFrame")
						or (sibling:IsA("GuiObject") and sibling.Name == "UpgradesPanel")
					)
				then
					sibling.Visible = false
				end
			end
			panel.Visible = true
			SoundFx.Play("Click")
		end
	end)

	local currentPayload: BoardPayload? = nil
	local lastActiveKey: string? = nil
	local celebrateUntil = 0

	local function refreshToggle(anyReady: boolean)
		if panel.Visible then
			toggle.Text = "Close"
			UiStyle.SetKind(toggle, "blue")
		else
			toggle.Text = if anyReady then "Tasks!" else "Tasks"
			UiStyle.SetKind(toggle, if anyReady then "gold" else "blue")
		end
	end

	local function refresh()
		local data = readPayload()
		currentPayload = data
		if not data then
			tracker.Visible = false
			return
		end

		local anyReady = data.bonusReady == true
		for index, view in rows do
			local taskData = data.tasks[index]
			view.card.Visible = taskData ~= nil
			if taskData then
				local ratio = math.clamp(taskData.progress / math.max(taskData.target, 1), 0, 1)
				local done = taskData.progress >= taskData.target
				local ready = done and not taskData.claimed
				if ready then
					anyReady = true
				end
				view.taskId = taskData.id
				view.claimable = ready
				view.title.Text = taskData.title
				view.goal.Text = taskData.goal
				view.fill.Size = UDim2.fromScale(ratio, 1)
				view.fill.Visible = ratio > 0
				UiStyle.SetGradient(view.fillGrad, if done then "gold" else "popFill")
				view.count.Text = string.format(
					"%s / %s",
					MegaPopMath.Commas(taskData.progress),
					MegaPopMath.Commas(taskData.target)
				)
				if taskData.claimed then
					view.button.Text = "Done ✓"
					UiStyle.SetKind(view.button, "grey")
				elseif ready then
					view.button.Text = "Claim +" .. MegaPopMath.Commas(taskData.coins)
					UiStyle.SetKind(view.button, "green")
				else
					view.button.Text = "🪙 " .. MegaPopMath.Commas(taskData.coins)
					UiStyle.SetKind(view.button, "gold")
				end
			end
		end

		local total = #data.tasks
		bonusCanClaim = data.bonusReady == true
		if data.bonusClaimed then
			bonusStatus.Text = "Free egg added to your Babies nest!"
			bonusButton.Text = "Claimed ✓"
			UiStyle.SetKind(bonusButton, "grey")
		elseif bonusCanClaim then
			bonusStatus.Text = "All 3 done — claim your free egg!"
			bonusButton.Text = "Claim Egg!"
			UiStyle.SetKind(bonusButton, "gold")
		else
			bonusStatus.Text = string.format("%d / %d tasks finished", data.doneCount, total)
			bonusButton.Text = string.format("%d / %d", data.doneCount, total)
			UiStyle.SetKind(bonusButton, "grey")
		end
		refreshToggle(anyReady)

		-- Update the side tracker (one task at a time, then the next).
		local showTracker = player:GetAttribute("TutorialDone") == true
			and not PopupQueue.IsTopPanelOpen()
		if not showTracker then
			tracker.Visible = false
			return
		end
		if os.clock() < celebrateUntil then
			return
		end
		local chain = data.chain
		local active = if data.activeIndex then data.tasks[data.activeIndex] else nil
		if chain then
			local ratio = math.clamp(chain.progress / math.max(chain.target, 1), 0, 1)
			trackerText.Text = chain.goal
			trackerFill.Size = UDim2.fromScale(ratio, 1)
			trackerFill.Visible = ratio > 0
			UiStyle.SetGradient(trackerGrad, "blue")
			trackerCount.Text = string.format(
				"Step %d/%d · %s / %s",
				chain.step,
				chain.total,
				MegaPopMath.Commas(chain.progress),
				MegaPopMath.Commas(chain.target)
			)
			tracker.Visible = true
			local key = "chain:" .. chain.id
			if lastActiveKey ~= nil and lastActiveKey ~= key then
				popBounce(trackerScale)
			end
			lastActiveKey = key
		elseif active then
			local ready = active.progress >= active.target and not active.claimed
			local ratio = math.clamp(active.progress / math.max(active.target, 1), 0, 1)
			trackerText.Text = active.title
			trackerFill.Size = UDim2.fromScale(ratio, 1)
			trackerFill.Visible = ratio > 0
			UiStyle.SetGradient(trackerGrad, if ready then "gold" else "blue")
			trackerCount.Text = if ready
				then "Claim +" .. MegaPopMath.Commas(active.coins) .. " coins"
				else string.format(
					"%s / %s",
					MegaPopMath.Commas(active.progress),
					MegaPopMath.Commas(active.target)
				)
			tracker.Visible = true
			local key = active.id .. (if ready then ":ready" else "")
			if lastActiveKey ~= nil and lastActiveKey ~= key then
				popBounce(trackerScale)
			end
			lastActiveKey = key
		elseif data.bonusReady then
			trackerText.Text = "Free Egg ready!"
			trackerFill.Size = UDim2.fromScale(1, 1)
			trackerFill.Visible = true
			UiStyle.SetGradient(trackerGrad, "gold")
			trackerCount.Text = "Open Tasks to claim"
			tracker.Visible = true
			if lastActiveKey ~= nil and lastActiveKey ~= "bonus" then
				popBounce(trackerScale)
			end
			lastActiveKey = "bonus"
		else
			tracker.Visible = false
			lastActiveKey = nil
		end
	end

	local feedbackId = 0
	local function showFeedback(message: string)
		feedbackId += 1
		local id = feedbackId
		feedback.Text = message
		feedback.Visible = true
		task.delay(Config.TaskBoard.ToastSeconds, function()
			if id == feedbackId then
				feedback.Visible = false
			end
		end)
	end

	claimRemote.OnClientEvent:Connect(function(status: unknown, targetId: unknown, coins: unknown)
		if status == "nest-full" then
			SoundFx.Play("NoCoins")
			showFeedback("Egg nest full! Hatch an egg in Babies first.")
			return
		end
		if status ~= "ok" then
			return
		end
		if typeof(targetId) == "string" and string.sub(targetId, 1, 6) == "chain:" then
			-- Starter step paid by the server: flash it on the tracker, then show the next step.
			SoundFx.Play("Daily")
			if not tracker.Visible then
				return
			end
			celebrateUntil = os.clock() + Config.TaskBoard.CelebrateSeconds
			trackerText.Text = "Step done! ✓"
			trackerFill.Size = UDim2.fromScale(1, 1)
			trackerFill.Visible = true
			UiStyle.SetGradient(trackerGrad, "gold")
			trackerCount.Text = if typeof(coins) == "number" and coins > 0
				then "+" .. MegaPopMath.Commas(coins) .. " coins"
				else "Nice!"
			popBounce(trackerScale)
			task.delay(Config.TaskBoard.CelebrateSeconds, refresh)
			return
		end
		if targetId == "bonus" then
			SoundFx.Play("TierFanfare")
			SoundFx.Play("Daily")
			popBounce(bonusScale)
			showFeedback("Free Egg added to your Babies nest! 🥚")
		else
			SoundFx.Play("Daily")
			for _, view in rows do
				if view.taskId == targetId then
					popBounce(view.scale)
					break
				end
			end
			if typeof(coins) == "number" and coins > 0 then
				showFeedback("Claimed +" .. MegaPopMath.Commas(coins) .. " coins!")
			end
		end
	end)

	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		local data = currentPayload
		if data then
			refresh()
		end
	end)
	PopupQueue.OnTopPanelChanged(refresh)
	player:GetAttributeChangedSignal("TaskBoardJson"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
	refresh()

	task.spawn(function()
		while panel.Parent do
			local data = currentPayload
			if data and typeof(data.resetAt) == "number" then
				timerLabel.Text =
					TaskBoardMath.FormatReset(data.resetAt - workspace:GetServerTimeNow())
			end
			task.wait(1)
		end
	end)
end

return table.freeze(TaskBoardUI)
