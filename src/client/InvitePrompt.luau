--!strict
-- Invite button (M8). It pops up at three happy moments, at most once per cooldown:
--   1. right after a POP, 2. after claiming the daily reward, 3. after unlocking a new food.
-- Moments only count after your first POP, so the button never interrupts the first minutes.
-- Tapping it opens Roblox's own invite dialog. No chat, no links, no personal info.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local BoostsChip = require(script.Parent.BoostsChip)
local SuperBite = require(script.Parent.Dopamine.SuperBite)
local PopupQueue = require(script.Parent.PopupQueue)
local UiStyle = require(script.Parent.UiStyle)

local InvitePrompt = {}

local player = Players.LocalPlayer
local lastShown = -math.huge
local showToken = 0
-- When the auto-hide timer runs out (os.clock), and how much was left when a panel opened.
local hideAt = 0
local remainingOnSuspend = 0

local gui: ScreenGui
local panel: Frame
local reasonLabel: TextLabel
local card: Frame

local function styleText(label: TextLabel | TextButton, color: Color3)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.6
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function hide()
	showToken += 1
	panel.Visible = false
	PopupQueue.Closed("Invite")
end

local function startHideTimer(seconds: number)
	showToken += 1
	local token = showToken
	hideAt = os.clock() + seconds
	task.delay(seconds, function()
		if showToken == token then
			hide()
		end
	end)
end

-- A panel opened over the button: hide it and pause its timer until the panel closes.
local function suspend(isSuspended: boolean)
	if isSuspended then
		showToken += 1
		remainingOnSuspend = math.max(hideAt - os.clock(), 0)
		panel.Visible = false
	else
		panel.Visible = true
		startHideTimer(math.max(remainingOnSuspend, Config.Invites.MinResumeSeconds))
	end
end

-- The button waits its turn in the join popup queue (and is dropped if it waits too long).
local function show(reason: string)
	PopupQueue.Request("Invite", function()
		reasonLabel.Text = reason
		panel.Visible = true
		startHideTimer(Config.Invites.ShowSeconds)
	end, function()
		return panel.Visible
	end, suspend)
end

local function moment(reason: string)
	local pops = player:GetAttribute("Pops")
	if typeof(pops) ~= "number" or pops < 1 then
		return
	end
	local now = os.clock()
	if now - lastShown < Config.Invites.CooldownSeconds then
		return
	end
	lastShown = now
	show(reason)
end

local function openInviteDialog()
	hide()
	task.spawn(function()
		local ok, canSend = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and canSend then
			local prompted, err = pcall(SocialService.PromptGameInvite, SocialService, player)
			if not prompted then
				warn("InvitePrompt: couldn't open the invite dialog:", err)
			end
		else
			warn("InvitePrompt: invites aren't available for this account right now.")
		end
	end)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "InvitePrompt"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local stack, stackGui = BoostsChip.RightStack()
	panel = Instance.new("Frame")
	panel.Name = "InviteToast"
	panel.LayoutOrder = 3
	-- Shared right-edge stack under BoostsChip and FriendChip, clear of center and THROW / Jump.
	panel.BackgroundColor3 = Color3.fromRGB(70, 40, 110)
	panel.BackgroundTransparency = 0.1
	panel.Visible = false
	panel.Parent = stack
	local grow = UiStyle.GrowWithHud(panel)
	corner(panel, 14)

	reasonLabel = Instance.new("TextLabel")
	reasonLabel.Name = "Reason"
	reasonLabel.BackgroundTransparency = 1
	styleText(reasonLabel, Color3.new(1, 1, 1))
	reasonLabel.Parent = panel

	local invite = Instance.new("TextButton")
	invite.Name = "InviteButton"
	invite.Text = "Invite a friend!"
	invite.Size = UDim2.new(1, -68, 0, Config.Ui.CloseButtonPx)
	invite.BackgroundColor3 = Color3.fromRGB(90, 200, 90)
	styleText(invite, Color3.new(1, 1, 1))
	invite.Parent = panel
	corner(invite, 12)
	invite.Activated:Connect(openInviteDialog)

	local help = Instance.new("TextButton")
	help.Name = "PartyRoomHelp"
	help.Text = "?"
	help.AnchorPoint = Vector2.new(1, 0)
	help.Size = UDim2.fromOffset(Config.Ui.CloseButtonPx, Config.Ui.CloseButtonPx)
	help.BackgroundColor3 = Color3.fromRGB(255, 200, 70)
	styleText(help, Color3.fromRGB(70, 40, 110))
	help.Parent = panel
	corner(help, 12)

	local function layoutToast()
		local m = UiStyle.RightStackLayout(stackGui.AbsoluteSize.X, stackGui.AbsoluteSize.Y)
		local reasonY = if m.compact then 4 else 6
		local reasonH = if m.compact then 20 else 24
		local buttonY = if m.compact then 26 else 34
		grow.Scale = UiStyle.CurrentScale()
		panel.Size = UDim2.fromOffset(
			math.min(Config.Ui.InviteToastWidthPx, m.width / grow.Scale),
			m.inviteHeight / grow.Scale
		)
		reasonLabel.Position = UDim2.fromOffset(10, reasonY)
		reasonLabel.Size = UDim2.new(1, -20, 0, reasonH)
		invite.Position = UDim2.fromOffset(10, buttonY)
		help.Position = UDim2.new(1, -10, 0, buttonY)
	end
	stackGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutToast)
	layoutToast()

	card = Instance.new("Frame")
	card.Name = "PartyRoomCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(340, 230)
	card.BackgroundColor3 = Color3.fromRGB(255, 248, 230)
	card.Visible = false
	card.Parent = gui
	corner(card, 16)

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(16, 10)
	title.Size = UDim2.new(1, -32, 0, 40)
	title.Text = "Party Room"
	styleText(title, Color3.fromRGB(70, 40, 110))
	title.Parent = card

	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(16, 54)
	body.Size = UDim2.new(1, -32, 0, 110)
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = "Invite a friend and they join this server with you. "
		.. "Throw food at a friend's blob: you earn coins and their blob grows faster. "
		.. "A friend who joins from your invite gets a Buddy reward!"
	if Config.Dopamine.Enabled then
		body.Text ..= "\n" .. SuperBite.HelpText()
	end
	styleText(body, Color3.fromRGB(60, 50, 70))
	body.TextStrokeTransparency = 1
	body.Parent = card

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Text = "Got it"
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -12)
	close.Size = UDim2.fromOffset(140, 44)
	close.BackgroundColor3 = Color3.fromRGB(90, 200, 90)
	styleText(close, Color3.new(1, 1, 1))
	close.Parent = card
	corner(close, 12)

	help.Activated:Connect(function()
		card.Visible = true
	end)
	close.Activated:Connect(function()
		card.Visible = false
	end)
end

-- Calls onRise when a whole-number player attribute goes up. The first value is a baseline.
local function onRise(attribute: string, onRiseCallback: () -> ())
	local last = player:GetAttribute(attribute)
	player:GetAttributeChangedSignal(attribute):Connect(function()
		local value = player:GetAttribute(attribute)
		if typeof(value) == "number" and typeof(last) == "number" and value > last then
			onRiseCallback()
		end
		last = value
	end)
end

function InvitePrompt.Init()
	build()
	-- The server grants the Buddy reward once; say thanks when it lands.
	player:GetAttributeChangedSignal("ReferralJustGranted"):Connect(function()
		reasonLabel.Text = "Buddy reward! You got a Buddy Cap"
		showToken += 1
		local token = showToken
		panel.Visible = true
		task.delay(Config.Invites.ShowSeconds, function()
			if showToken == token then
				panel.Visible = false
			end
		end)
	end)
	onRise("Pops", function()
		moment("What a POP! Show a friend?")
	end)
	onRise("DailyStreak", function()
		moment("Daily reward! Play with a friend?")
	end)
	onRise("FoodLevel", function()
		moment("New food! Feed blobs together?")
	end)
end

return table.freeze(InvitePrompt)
