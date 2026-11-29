--!strict
-- Welcome-back card for Snack-While-Away (F3). Display only: the server already added the
-- offline mass and reports it through the OfflineSeconds, OfflineMassGained, OfflineFull and
-- OfflineReportId player attributes (see src/server/OfflineFill.luau).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local OfflineMath = require(ReplicatedStorage.Shared.OfflineMath)
local PopupQueue = require(script.Parent.PopupQueue)
local Startup = require(script.Parent.Startup)

local player = Players.LocalPlayer
local CLOSE_ACTION = "WelcomeBackClose"
local CARD_WIDTH = 320
local CARD_HEIGHT = 212
local BACKGROUND = Color3.fromRGB(30, 24, 56)
local ACCENT = Color3.fromRGB(95, 42, 165)
local READY = Color3.fromRGB(255, 204, 62)

local WelcomeBack = {}

local function withCommas(value: number): string
	local digits = string.format("%.0f", value)
	return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function numberAttribute(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

-- The three card lines for a server report.
function WelcomeBack.Lines(
	seconds: number,
	massGained: number,
	full: boolean,
	mass: number,
	popMass: number
): (string, string, string)
	local away = OfflineMath.FormatDuration(seconds)
	local snacks = math.floor(massGained)
	local headline = if snacks > 0
		then string.format(
			"While you were away (%s), your blob munched %s %s!",
			away,
			withCommas(snacks),
			if snacks == 1 then "snack" else "snacks"
		)
		else string.format("While you were away (%s), your blob took a cozy nap!", away)
	local status = if full then "It's READY TO POP!" else "It's still hungry. Keep feeding!"
	local fullIn = if full
		then "Go POP it for a big coin splash!"
		elseif popMass > 0 then "Full in " .. OfflineMath.FormatDuration(
			OfflineMath.SecondsToFull(mass, popMass)
		) .. " while you're away."
		else "Keep feeding to grow your blob!"
	return headline, status, fullIn
end

local function label(parent: Instance, y: number, height: number, size: number): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(14, y)
	text.Size = UDim2.new(1, -28, 0, height)
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextWrapped = true
	text.TextScaled = true
	text.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = text
	return text
end

type Card = {
	frame: Frame,
	scale: UIScale,
	headline: TextLabel,
	status: TextLabel,
	fullIn: TextLabel,
	close: TextButton,
}

local function buildCard(gui: ScreenGui): Card
	local frame = Instance.new("Frame")
	frame.Name = "WelcomeBackCard"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	-- 90% of the screen width, never wider than CARD_WIDTH, so it fits a 360 px phone.
	frame.Size = UDim2.new(0.9, 0, 0, CARD_HEIGHT)
	frame.BackgroundColor3 = BACKGROUND
	frame.Visible = false
	frame.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(CARD_WIDTH, CARD_HEIGHT)
	limit.Parent = frame
	Instance.new("UICorner").Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = ACCENT
	stroke.Thickness = 3
	stroke.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	label(frame, 10, 22, 20).Text = "Welcome back!"
	local fullIn = label(frame, 120, 20, 14)
	fullIn.TextColor3 = Color3.fromRGB(205, 195, 235)

	local close = Instance.new("TextButton")
	close.Name = "CloseButton"
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.new(0.5, 0, 1, -10)
	close.Size = UDim2.fromOffset(160, 56)
	close.BackgroundColor3 = ACCENT
	close.TextColor3 = Color3.new(1, 1, 1)
	close.Font = Enum.Font.GothamBold
	close.TextSize = 18
	close.Text = "Yay!"
	close.Parent = frame
	Instance.new("UICorner").Parent = close

	return {
		frame = frame,
		scale = scale,
		headline = label(frame, 38, 52, 17),
		status = label(frame, 94, 24, 20),
		fullIn = fullIn,
		close = close,
	}
end

function WelcomeBack.Init()
	local playerGui = Startup.Wait(player, "PlayerGui", "WelcomeBack")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "WelcomeBackGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = playerGui
	local card = buildCard(gui)

	local function hide()
		card.frame.Visible = false
		ContextActionService:UnbindAction(CLOSE_ACTION)
		PopupQueue.Closed("WelcomeBack")
	end
	-- Controller B closes the card; the button works with touch, mouse and gamepad A.
	local function bindClose()
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, inputState)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			hide()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	end
	-- A panel opened over the card: hide it (and free B for the panel) until the panel closes.
	local function suspend(isSuspended: boolean)
		card.frame.Visible = not isSuspended
		if isSuspended then
			ContextActionService:UnbindAction(CLOSE_ACTION)
		else
			bindClose()
		end
	end
	local function draw()
		if numberAttribute("OfflineReportId") <= 0 then
			return
		end
		local full = player:GetAttribute("OfflineFull") == true
		local headline, status, fullIn = WelcomeBack.Lines(
			numberAttribute("OfflineSeconds"),
			numberAttribute("OfflineMassGained"),
			full,
			numberAttribute("Mass"),
			numberAttribute("PopMass")
		)
		card.headline.Text = headline
		card.status.Text = status
		card.status.TextColor3 = if full then READY else Color3.new(1, 1, 1)
		card.fullIn.Text = fullIn
		card.frame.Visible = true
		card.scale.Scale = 0.6
		TweenService:Create(card.scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
		bindClose()
	end

	-- The card waits its turn in the join popup queue.
	local function show()
		PopupQueue.Request("WelcomeBack", draw, function()
			return card.frame.Visible
		end, suspend)
	end

	card.close.Activated:Connect(hide)
	gui.Destroying:Connect(function()
		ContextActionService:UnbindAction(CLOSE_ACTION)
	end)
	player:GetAttributeChangedSignal("OfflineReportId"):Connect(show)
	-- The server may have reported before this script started.
	if numberAttribute("OfflineReportId") > 0 then
		show()
	end
end

return table.freeze(WelcomeBack)
