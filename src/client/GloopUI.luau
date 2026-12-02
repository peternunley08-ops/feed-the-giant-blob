--!strict
-- The Great Gloop HUD (issue #80): the server-wide "wakes in 0:59" banner, the big shared
-- progress bar with the timer and your own throws, the top 5 feeders, the result banner and
-- the admin "Wake Gloop" button. Everything is text and bars, so it works without chat.
--
-- It only draws what the server's Gloop* attributes say; the server decides everything.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local GloopMath = require(ReplicatedStorage.Shared.GloopMath)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)

local GloopUI = {}

local settings = Config.GreatGloop
local PURPLE = Color3.fromRGB(143, 92, 242)
local DARK = Color3.fromRGB(40, 24, 70)
local GOLD = Color3.fromRGB(255, 211, 65)
local PANEL_WIDTH = 440
local PANEL_HEIGHT = 145
local ROW_HEIGHT = 22
local BOARD_WIDTH = 190
-- The board sits right of the centred 420 px banner stack. It shows only when it also clears the
-- right-hand column, whose widest item is the Drop odds panel (250 px + 12 px margin, DropsFx);
-- Music, Babies, the Frenzy chip and the Invite card are all narrower.
local RIGHT_COLUMN_WIDTH = 262
local BOARD_MIN_VIEWPORT = 2 * (210 + 4 + BOARD_WIDTH + 4 + RIGHT_COLUMN_WIDTH)
-- Phones in landscape: drop the two-line rewards text so the panel covers less of the blob.
local COMPACT_HEIGHT = 500
local REWARDS_HEIGHT = 34
local TOUCH = UserInputService.TouchEnabled
local TOUCH_TRACK_TOP = Config.Ui.CloseButtonPx
local TOUCH_TRACK_HEIGHT = 16
local TOUCH_CLOSED_HEIGHT = TOUCH_TRACK_TOP + TOUCH_TRACK_HEIGHT + 6
local TOUCH_OPEN_HEIGHT = TOUCH_CLOSED_HEIGHT + 84

local player = Players.LocalPlayer

type Row = { n: string, p: number, u: number }
type Widgets = {
	gui: ScreenGui,
	warning: TextLabel,
	panel: Frame,
	title: TextLabel,
	fill: Frame,
	percent: TextLabel,
	mine: TextLabel,
	rewardsText: TextLabel,
	odds: TextLabel,
	board: Frame,
	rows: { TextLabel },
	result: TextLabel,
	resultUntil: number,
	rewards: { [TextLabel]: boolean },
}

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function limit(parent: GuiObject, height: number)
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(PANEL_WIDTH, height)
	constraint.Parent = parent
end

local function label(parent: Instance, size: UDim2, position: UDim2): TextLabel
	local result = Instance.new("TextLabel")
	result.BackgroundTransparency = 1
	result.Size = size
	result.Position = position
	result.Font = Enum.Font.FredokaOne
	result.TextScaled = true
	result.TextColor3 = Color3.new(1, 1, 1)
	result.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Color = DARK
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = result
	result.Parent = parent
	return result
end

-- A centered top banner (the result and reward cards).
local function banner(name: string, height: number, color: Color3): TextLabel
	local result = label(PopupQueue.TopBanners(), UDim2.new(1, 0, 0, height), UDim2.new())
	result.Name = name
	result.LayoutOrder = 24
	result.BackgroundColor3 = color
	result.BackgroundTransparency = 0.08
	result.TextWrapped = true
	result.Visible = false
	round(result, 12)
	limit(result, height)
	return result
end

local function warningStrip(playerGui: Instance): TextLabel
	local height = settings.WarningHudHeight
	if TOUCH then
		local result = banner("GloopWarning", height, PURPLE)
		result.TextWrapped = false
		result.TextTruncate = Enum.TextTruncate.AtEnd
		return result
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "GloopWarning"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = settings.WarningHudDisplayOrder
	gui.Parent = playerGui
	local result =
		label(gui, UDim2.new(1, -24, 0, height), UDim2.new(0.5, 0, 0, settings.WarningHudOffsetY))
	result.Name = "GloopWarning"
	result.AnchorPoint = Vector2.new(0.5, 0)
	result.BackgroundColor3 = PURPLE
	result.BackgroundTransparency = 0.08
	result.TextTruncate = Enum.TextTruncate.AtEnd
	result.Active = false
	result.Visible = false
	round(result, 10)
	limit(result, height)
	return result
end

local function number(name: string): number
	local value = ReplicatedStorage:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(whole // 60, whole % 60)
end

local function topRows(): { Row }
	local raw = ReplicatedStorage:GetAttribute("GloopTopJson")
	local ok, rows = pcall(function(): any
		return HttpService:JSONDecode(if typeof(raw) == "string" then raw else "[]")
	end)
	local result: { Row } = {}
	if ok and typeof(rows) == "table" then
		for _, row in rows do
			if
				typeof(row) == "table"
				and typeof(row.n) == "string"
				and typeof(row.p) == "number"
				and typeof(row.u) == "number"
			then
				table.insert(result, { n = row.n, p = row.p, u = row.u })
			end
		end
	end
	return result
end

local function buildPanel(w: Widgets)
	local panel = Instance.new("Frame")
	panel.Name = "GloopPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.LayoutOrder = 24
	panel.Size = UDim2.new(1, 0, 0, PANEL_HEIGHT)
	panel.BackgroundColor3 = DARK
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Parent = PopupQueue.TopBanners()
	round(panel, 14)
	if TOUCH then
		local compactLimit = Instance.new("UISizeConstraint")
		compactLimit.MaxSize = Vector2.new(Config.Ui.TouchEventWidthPx, TOUCH_OPEN_HEIGHT)
		compactLimit.Parent = panel
	else
		limit(panel, PANEL_HEIGHT)
	end

	w.title = label(panel, UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 4))
	w.title.TextColor3 = GOLD
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(8, 34)
	track.Size = UDim2.new(1, -16, 0, 24)
	track.BackgroundColor3 = Color3.fromRGB(70, 50, 110)
	track.Parent = panel
	round(track, 12)
	w.fill = Instance.new("Frame")
	w.fill.Size = UDim2.fromScale(0, 1)
	w.fill.BackgroundColor3 = PURPLE
	w.fill.Parent = track
	round(w.fill, 12)
	w.percent = label(track, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	w.mine = label(panel, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 60))
	local rewards = label(panel, UDim2.new(1, -16, 0, REWARDS_HEIGHT), UDim2.fromOffset(8, 79))
	rewards.TextWrapped = true
	rewards.Text = ("On POP: %d+ hits earn a token and a free prize chance\n%d+ hits earn more coins"):format(
		settings.MinRewardHits,
		settings.MinHits
	)
	local odds = label(panel, UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 113))
	odds.Text = GloopMath.OddsText()
	odds.TextWrapped = true
	odds.TextColor3 = Color3.fromRGB(220, 205, 255)
	w.rewardsText = rewards
	w.odds = odds
	w.panel = panel
	if TOUCH then
		local details = Instance.new("TextButton")
		details.Name = "Details"
		details.AnchorPoint = Vector2.new(1, 0)
		details.Position = UDim2.new(1, -5, 0, 0)
		details.Size = UDim2.fromOffset(68, Config.Ui.CloseButtonPx)
		details.BackgroundTransparency = 1
		details.Text = "Details"
		details.Font = Enum.Font.GothamBold
		details.TextSize = 13
		details.TextColor3 = Color3.new(1, 1, 1)
		details.Parent = panel
		w.title.Size = UDim2.new(1, -90, 0, 40)
		w.title.Position = UDim2.fromOffset(8, 1)
		track.Position = UDim2.fromOffset(8, TOUCH_TRACK_TOP)
		track.Size = UDim2.new(1, -16, 0, TOUCH_TRACK_HEIGHT)
		w.mine.Position = UDim2.fromOffset(8, TOUCH_CLOSED_HEIGHT)
		rewards.Position = UDim2.fromOffset(8, TOUCH_CLOSED_HEIGHT + 18)
		odds.Position = UDim2.fromOffset(8, TOUCH_CLOSED_HEIGHT + 54)
		local function setExpanded(expanded: boolean)
			details.Text = if expanded then "Less" else "Details"
			w.mine.Visible = expanded
			rewards.Visible = expanded
			odds.Visible = expanded
			panel.Size =
				UDim2.new(1, 0, 0, if expanded then TOUCH_OPEN_HEIGHT else TOUCH_CLOSED_HEIGHT)
		end
		details.Activated:Connect(function()
			setExpanded(not odds.Visible)
		end)
		panel:GetPropertyChangedSignal("Visible"):Connect(function()
			if not panel.Visible then
				setExpanded(false)
			end
		end)
		setExpanded(false)
	end
end

local function buildBoard(w: Widgets)
	local board = Instance.new("Frame")
	board.Name = "GloopTop"
	-- Beside the banner stack (same top as PopupQueue.TopBanners), not under it, so it stays off the middle.
	board.Position = UDim2.new(0.5, 214, 0, 86)
	board.Size = UDim2.fromOffset(BOARD_WIDTH, ROW_HEIGHT * (settings.LeaderboardRows + 1) + 8)
	board.BackgroundColor3 = DARK
	board.BackgroundTransparency = 0.2
	board.Visible = false
	board.Parent = w.gui
	round(board, 10)
	local heading = label(board, UDim2.new(1, -12, 0, ROW_HEIGHT), UDim2.fromOffset(6, 4))
	heading.Text = "Top Gloop feeders"
	heading.TextColor3 = GOLD
	w.rows = {}
	for index = 1, settings.LeaderboardRows do
		local row = label(
			board,
			UDim2.new(1, -12, 0, ROW_HEIGHT - 2),
			UDim2.fromOffset(6, 4 + ROW_HEIGHT * index)
		)
		row.TextXAlignment = Enum.TextXAlignment.Left
		table.insert(w.rows, row)
	end
	w.board = board
end

local function build(playerGui: Instance): Widgets
	local gui = Instance.new("ScreenGui")
	gui.Name = "GreatGloop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.Parent = playerGui
	-- buildPanel and buildBoard fill in the rest of the fields.
	local w: Widgets = {
		gui = gui,
		warning = warningStrip(playerGui),
		result = banner("GloopResult", 56, DARK),
		resultUntil = 0,
		rewards = {},
	} :: any
	buildPanel(w)
	buildBoard(w)
	return w
end

local function renderBoard(w: Widgets)
	local rows = topRows()
	for index, row in w.rows do
		local entry = rows[index]
		row.Text = if entry then ("%d. %s  %d%%"):format(index, entry.n, entry.p) else ""
		row.TextColor3 = if entry and entry.u == player.UserId then GOLD else Color3.new(1, 1, 1)
	end
end

local function renderAwake(w: Widgets, now: number)
	local fill, goal = number("GloopFill"), number("GloopGoal")
	local title = if TOUCH then "Great Gloop  %s" else "THE GREAT GLOOP IS AWAKE!  %s"
	w.title.Text = title:format(clock(number("GloopEndsAt") - now))
	w.fill.Size = UDim2.fromScale(math.clamp(fill / math.max(1, goal), 0, 1), 1)
	w.percent.Text = ("%d%% full"):format(GloopMath.Percent(fill, goal))
	local hits = player:GetAttribute("GloopHits")
	local mine = player:GetAttribute("GloopFill")
	local myHits = if typeof(hits) == "number" then hits else 0
	local myFill = if typeof(mine) == "number" then mine else 0
	w.mine.Text = if myHits > 0
		then ("You: %d throws (%d%% of the goal)"):format(myHits, GloopMath.Percent(myFill, goal))
		else "Throw food at its mouth from the plaza!"
end

local function fitLayout(w: Widgets)
	local compact = w.gui.AbsoluteSize.Y < COMPACT_HEIGHT
	w.rewardsText.Visible = not compact
	w.odds.Position = UDim2.fromOffset(8, if compact then 79 else 79 + REWARDS_HEIGHT)
	w.panel.Size =
		UDim2.new(1, 0, 0, if compact then PANEL_HEIGHT - REWARDS_HEIGHT else PANEL_HEIGHT)
end

local function render(w: Widgets, now: number, refreshTimers: boolean)
	local state = ReplicatedStorage:GetAttribute("GloopState")
	local awake = state == "Awake"
	local show = player:GetAttribute("TutorialDone") == true and not PopupQueue.IsTopPanelOpen()
	local wasWarning, wasPanel = w.warning.Visible, w.panel.Visible
	w.warning.Visible = state == "Warning" and (not TOUCH or not PopupQueue.IsTopPanelOpen())
	if (refreshTimers or not wasWarning) and w.warning.Visible then
		w.warning.Text = ("The Great Gloop wakes in %s! Run to the plaza!"):format(
			clock(number("GloopWakesAt") - now)
		)
	end
	w.panel.Visible = show and awake
	w.result.Visible = show and (state == "Popped" or state == "Napping") and now < w.resultUntil
	w.board.Visible = (w.panel.Visible or w.result.Visible)
		and w.gui.AbsoluteSize.X >= BOARD_MIN_VIEWPORT
	for reward in w.rewards do
		reward.Visible = show
	end
	if w.panel.Visible then
		if not TOUCH then
			fitLayout(w)
		end
		if refreshTimers or not wasPanel then
			renderAwake(w, now)
		else
			local fill, goal = number("GloopFill"), number("GloopGoal")
			w.fill.Size = UDim2.fromScale(math.clamp(fill / math.max(1, goal), 0, 1), 1)
		end
	end
end

local function showResult(w: Widgets, state: string)
	local nextAt = GloopMath.MinuteLabel(number("GloopWakesAt"))
	w.result.Text = if state == "Popped"
		then "YOU DID IT! The Great Gloop POPPED!"
		else ("The Gloop yawned and went back to sleep. Next time at %s!"):format(nextAt)
	w.resultUntil = workspace:GetServerTimeNow() + settings.ResultSeconds
	render(w, workspace:GetServerTimeNow(), true)
end

-- "Thanks for helping! +12,345 coins · +1 Gloop Token · You won the Gloop Earmuffs!" under
-- the result banner. The server already paid everything before this message arrives.
local function showReward(w: Widgets, coins: any, tokens: any, prizeName: any)
	if typeof(coins) ~= "number" or typeof(tokens) ~= "number" or typeof(prizeName) ~= "string" then
		return
	end
	local parts = { "Thanks for helping! +" .. MegaPopMath.Commas(coins) .. " coins" }
	if tokens > 0 then
		table.insert(parts, ("+%d Gloop Token%s"):format(tokens, if tokens == 1 then "" else "s"))
	end
	if prizeName ~= "" then
		table.insert(parts, "You won the " .. prizeName .. "!")
	end
	local card = banner("GloopReward", 48, Color3.fromRGB(70, 140, 70))
	card.LayoutOrder = 25
	card.Text = table.concat(parts, "  ·  ")
	w.rewards[card] = true
	render(w, workspace:GetServerTimeNow(), true)
	SoundFx.Play(if prizeName ~= "" then "TierFanfare" else "CoinShower")
	task.delay(settings.ResultSeconds + 2, function()
		w.rewards[card] = nil
		card:Destroy()
	end)
end

local function addAdminButton(gui: ScreenGui)
	if player:GetAttribute("LiveOpsAdmin") ~= true or gui:FindFirstChild("AdminGloop") then
		return
	end
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "GloopUI")
	local remote = remotes and Startup.Wait(remotes, RemoteNames.AdminGloop, "GloopUI")
	if not remote or not remote:IsA("RemoteEvent") or gui:FindFirstChild("AdminGloop") then
		return
	end
	-- Right column under "Music: On" (Feast 4, Babies 42, Music 86): never on Start Feast or Babies, and ends at 164 where the Babies panel starts. Hiding it is a convenience; the server checks.
	local button = Instance.new("TextButton")
	button.Name = "AdminGloop"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -8, 0, 134)
	button.Size = UDim2.fromOffset(82, 30)
	button.BackgroundColor3 = DARK
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = PURPLE
	button.Text = "Wake Gloop"
	button.Parent = gui
	round(button, 10)
	local busy = false
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		remote:FireServer()
		button.Text = "Sent!"
		task.wait(settings.ButtonFeedbackSeconds)
		button.Text = "Wake Gloop"
		busy = false
	end)
end

function GloopUI.Init()
	local playerGui = Startup.Wait(player, "PlayerGui", "GloopUI")
	if not playerGui then
		return
	end
	local w = build(playerGui)
	PopupQueue.OnTopPanelChanged(function()
		render(w, workspace:GetServerTimeNow(), true)
	end)
	local lastState = ReplicatedStorage:GetAttribute("GloopState")
	ReplicatedStorage:GetAttributeChangedSignal("GloopState"):Connect(function()
		local state = ReplicatedStorage:GetAttribute("GloopState")
		if state == lastState then
			return
		end
		local previous = lastState
		lastState = state
		if state == "Warning" then
			SoundFx.Play("Daily")
		elseif previous == "Awake" and (state == "Popped" or state == "Napping") then
			showResult(w, state)
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("GloopTopJson"):Connect(function()
		renderBoard(w)
	end)
	renderBoard(w)
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "GloopUI")
	local reward = remotes and Startup.Wait(remotes, RemoteNames.GloopReward, "GloopUI")
	if reward and reward:IsA("RemoteEvent") then
		reward.OnClientEvent:Connect(function(coins: any, tokens: any, prizeName: any)
			showReward(w, coins, tokens, prizeName)
		end)
	end
	player:GetAttributeChangedSignal("LiveOpsAdmin"):Connect(function()
		task.spawn(addAdminButton, w.gui)
	end)
	task.spawn(addAdminButton, w.gui)
	local lastSecond = -1
	local dirty = false -- text that is not a timer (percent, my throws) redraws as soon as it changes
	local function markDirty()
		dirty = true
	end
	ReplicatedStorage:GetAttributeChangedSignal("GloopFill"):Connect(markDirty)
	player:GetAttributeChangedSignal("GloopHits"):Connect(markDirty)
	player:GetAttributeChangedSignal("GloopFill"):Connect(markDirty)
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		local second = math.floor(now)
		local refreshTimers = second ~= lastSecond or dirty
		dirty = false
		if refreshTimers then
			lastSecond = second
		end
		render(w, now, refreshTimers)
	end)
end

return table.freeze(GloopUI)
