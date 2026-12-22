--!strict
-- Welcome card (issue #295): one centred card after the loading screen with the title, a live
-- blob, a big green Play! and a small What's new button that flips to the update notes
-- (Config.LiveOps.WhatsNew). Returning players see it before other queued cards.
-- New players go straight to their plot and learn the loop by feeding their blob.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local UiStyle = require(script.Parent.UiStyle)

local ID = "Welcome"
local DISPLAY_ORDER = 15 -- above the HUD and LiveOps (10), below the loading screen (1000)
local PAD = Config.Ui.CardPadPx
local MONTHS =
	{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

export type WelcomeLayout = {
	cardWidth: number,
	cardHeight: number,
	compact: boolean,
	titlePx: number,
	buttonPx: number,
	whatsNewWidthPx: number,
	helloPx: number,
	middleTop: number,
	middleHeight: number,
	viewportWidth: number,
	viewportHeight: number,
}

local settings = Config.Welcome
local player = Players.LocalPlayer
local WelcomeCard = {}

local gui: ScreenGui? = nil

-- Pure card geometry: caps to SafeScale of the safe area on phones and MaxSize on big screens,
-- tightening chrome on short landscape phones so the hero blob keeps ~1.6x its original size.
function WelcomeCard.Layout(safeW: number, safeH: number): WelcomeLayout
	local w = if safeW > 0 then safeW else 1280
	local h = if safeH > 0 then safeH else 720
	local cardW = math.min(settings.MaxSize.X, math.floor(w * settings.SafeScale))
	local cardH = math.min(settings.MaxSize.Y, math.floor(h * settings.SafeScale))
	local compact = cardH < settings.CompactHeightPx
	local titlePx = if compact then settings.CompactTitlePx else settings.TitlePx
	local buttonPx = if compact then settings.CompactButtonPx else settings.ButtonPx
	local helloPx = if compact then settings.CompactHelloPx else settings.HelloPx
	local innerGap = settings.InnerGapPx
	local middleTop = PAD + titlePx + innerGap
	local middleHeight = math.max(0, cardH - middleTop - innerGap - buttonPx - PAD)
	return {
		cardWidth = cardW,
		cardHeight = cardH,
		compact = compact,
		titlePx = titlePx,
		buttonPx = buttonPx,
		whatsNewWidthPx = settings.WhatsNewWidthPx,
		helloPx = helloPx,
		middleTop = middleTop,
		middleHeight = middleHeight,
		viewportWidth = math.max(0, cardW - 2 * PAD),
		viewportHeight = math.max(0, middleHeight - helloPx),
	}
end

local function text(parent: Instance, value: string, maxPx: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = UiStyle.Font
	label.Text = value
	label.TextColor3 = UiStyle.Ink
	label.TextScaled = true
	label.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxPx
	limit.Parent = label
	label.Parent = parent
	return label
end

-- Fixed-size wrapped line for the scrolling notes (TextScaled cannot grow with AutomaticSize).
local function noteLine(parent: Instance, value: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Font = UiStyle.Font
	label.Text = value
	label.TextColor3 = UiStyle.Text
	label.TextSize = settings.NotesTextPx
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.LayoutOrder = order
	label.Parent = parent
	return label
end

local function releasedOn(): string
	local day = Config.LiveOps.ReleasedOn
	return ("%s %d, %d"):format(MONTHS[day.Month], day.Day, day.Year)
end

-- A copy of the plot blob template, turning gently unless Reduced Motion is on.
local function liveBlob(viewport: ViewportFrame): RBXScriptConnection?
	local map = workspace:WaitForChild("Map", settings.LoadingWaitSeconds)
	local templates = map and map:WaitForChild("Templates", settings.LoadingWaitSeconds)
	local template = templates and templates:FindFirstChild("BlobTemplate")
	if not template or not template:IsA("Model") then
		return nil
	end
	local blob = template:Clone()
	blob:PivotTo(CFrame.new())
	local box, size = blob:GetBoundingBox()
	blob.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = settings.CameraFov
	local reducedMotion = PopImpact.ReducedMotion()
	local bobHalf = if reducedMotion then 0 else settings.BobStuds * 0.5
	local center = box.Position + Vector3.new(0, bobHalf, 0)
	camera.CFrame = CFrame.lookAt(
		center + Vector3.new(0, 0, size.Y * settings.CameraDistanceMultiplier),
		center
	)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	if reducedMotion then
		return nil
	end
	local started = os.clock()
	return RunService.Heartbeat:Connect(function()
		local phase = (os.clock() - started) / settings.SwaySeconds * 2 * math.pi
		blob:PivotTo(
			CFrame.new(0, math.abs(math.sin(phase)) * settings.BobStuds, 0)
				* CFrame.Angles(0, math.sin(phase) * settings.SwayRadians, 0)
		)
	end)
end

local function candy(parent: Instance, label: string, kind: string): TextButton
	local button = Instance.new("TextButton")
	button.Text = label
	UiStyle.Candy(button, kind)
	button.Parent = parent
	return button
end

local function build(): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = "WelcomeCard"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = DISPLAY_ORDER
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	-- Dim the world and catch stray taps behind the card.
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = UiStyle.Ink
	shade.BackgroundTransparency = 0.45
	shade.Active = true
	shade.Parent = screen

	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.BackgroundTransparency = 1
	local pop = Instance.new("UIScale")
	pop.Parent = holder
	holder.Parent = screen

	-- Paper stack: a tilted sheet peeks out behind the card.
	local under = Instance.new("Frame")
	under.Size = UDim2.fromScale(1, 1)
	UiStyle.Card(under)
	under.BackgroundColor3 = UiStyle.Raised
	under.Parent = holder
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	UiStyle.Card(card)
	card.Parent = holder

	local titleStrip = Instance.new("Frame")
	titleStrip.Position = UDim2.fromOffset(PAD, PAD)
	titleStrip.BackgroundColor3 = Color3.new(1, 1, 1)
	UiStyle.Round(titleStrip, UiStyle.InnerRadius())
	UiStyle.Outline(titleStrip)
	UiStyle.Gradient(titleStrip, "gold")
	titleStrip.Parent = card
	local title = text(titleStrip, "FEED THE GIANT BLOB!", 40)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.Size = UDim2.new(1, -16, 1, -8)

	-- Middle area between the title and the button row; holds one page at a time.
	local welcome = Instance.new("Frame")
	welcome.BackgroundTransparency = 1
	welcome.Parent = card
	local viewport = Instance.new("ViewportFrame")
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.fromScale(0.5, 0)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(200, 200, 210)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Parent = welcome
	local hello = text(welcome, "Welcome to Feed the Giant Blob!", 26)
	hello.TextColor3 = UiStyle.Text -- on the dusk card; the title sits on gold

	local notes = Instance.new("ScrollingFrame")
	notes.BackgroundTransparency = 1
	notes.BorderSizePixel = 0
	notes.CanvasSize = UDim2.new()
	notes.AutomaticCanvasSize = Enum.AutomaticSize.Y
	notes.ScrollingDirection = Enum.ScrollingDirection.Y
	notes.ScrollBarThickness = 6
	notes.ScrollBarImageColor3 = UiStyle.SubText
	notes.Visible = false
	notes.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = notes
	local notesPad = Instance.new("UIPadding")
	notesPad.PaddingLeft = UDim.new(0, 8)
	notesPad.PaddingRight = UDim.new(0, 14) -- clear of the scroll bar
	notesPad.Parent = notes
	local heading = noteLine(notes, "What's new in v" .. Config.Version, 0)
	heading.TextSize = settings.NotesTextPx + 6
	heading.TextXAlignment = Enum.TextXAlignment.Center
	local date = noteLine(notes, releasedOn(), 1)
	date.TextXAlignment = Enum.TextXAlignment.Center
	date.TextTransparency = 0.3
	for index, line in Config.LiveOps.WhatsNew do
		noteLine(notes, "• " .. line, index + 1)
	end

	-- Button row: a wide green Play! and a compact What's new button beside it.
	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.new(0, PAD, 1, -PAD)
	row.BackgroundTransparency = 1
	row.Parent = card
	local play = candy(row, "Play!", "green")
	play.Name = "Play"
	local face = play:FindFirstChild("Face")
	local limit = face and face:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = 36 -- one big obvious word
	end
	local flip = candy(row, "What's new", "blue")
	flip.Name = "WhatsNew"
	flip.AnchorPoint = Vector2.new(1, 0)
	flip.Position = UDim2.fromScale(1, 0)
	local flipFace = flip:FindFirstChild("Face")
	if flipFace and flipFace:IsA("TextLabel") then
		flipFace.TextWrapped = true -- two short lines in the button
	end

	local function applyLayout()
		local safeSize = screen.AbsoluteSize
		local m = WelcomeCard.Layout(safeSize.X, safeSize.Y)
		holder.Size = UDim2.fromOffset(m.cardWidth, m.cardHeight)
		under.Rotation = if m.compact then settings.CompactSheetTilt else settings.SheetTilt
		titleStrip.Size = UDim2.new(1, -2 * PAD, 0, m.titlePx)
		local middleSize = UDim2.fromOffset(m.viewportWidth, m.middleHeight)
		welcome.Position = UDim2.fromOffset(PAD, m.middleTop)
		welcome.Size = middleSize
		notes.Position = welcome.Position
		notes.Size = middleSize
		local heroSize = math.min(m.viewportWidth, m.viewportHeight)
		viewport.Size = UDim2.fromOffset(heroSize, heroSize)
		hello.Position = UDim2.new(0, 0, 1, -m.helloPx)
		hello.Size = UDim2.new(1, 0, 0, m.helloPx)
		row.Size = UDim2.new(1, -2 * PAD, 0, m.buttonPx)
		play.Size = UDim2.new(1, -(m.whatsNewWidthPx + PAD), 1, 0)
		flip.Size = UDim2.fromOffset(m.whatsNewWidthPx, m.buttonPx)
	end
	applyLayout()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)

	flip.Activated:Connect(function()
		SoundFx.Play("Click")
		local showNotes = not notes.Visible
		notes.Visible = showNotes
		notes.CanvasPosition = Vector2.zero
		welcome.Visible = not showNotes
		flip.Text = if showNotes then "Back" else "What's new"
	end)

	local sway = nil :: RBXScriptConnection?
	task.spawn(function()
		sway = liveBlob(viewport)
		if not screen.Parent and sway then
			sway:Disconnect()
		end
	end)
	local closing = false
	play.Activated:Connect(function()
		if closing then
			return
		end
		closing = true
		SoundFx.Play("Click", nil, nil, Config.Ui.PanelCloseSpeed, true)
		if GuiService.SelectedObject == play then
			GuiService.SelectedObject = nil
		end
		local function finish()
			if sway then
				sway:Disconnect()
			end
			screen:Destroy()
			gui = nil
			PopupQueue.Closed(ID)
		end
		if PopImpact.ReducedMotion() then
			finish()
			return
		end
		local shrink = TweenService:Create(
			pop,
			TweenInfo.new(
				Config.Ui.PanelCloseSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			),
			{ Scale = Config.Ui.PanelStartScale }
		)
		shrink.Completed:Connect(finish)
		shrink:Play()
	end)

	screen.Parent = player:WaitForChild("PlayerGui")
	applyLayout()
	SoundFx.Play("Click")
	if not PopImpact.ReducedMotion() then
		pop.Scale = Config.Ui.PanelStartScale
		TweenService:Create(
			pop,
			TweenInfo.new(
				Config.Ui.PanelPopSeconds,
				Enum.EasingStyle.Back,
				Enum.EasingDirection.Out
			),
			{ Scale = 1 }
		):Play()
	end
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = play -- A presses Play!
	end
	return screen
end

-- Waits for the ReplicatedFirst loading card to fade, then draws the card.
local function open()
	if gui then
		return
	end
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		local deadline = os.clock() + settings.LoadingWaitSeconds
		while playerGui:FindFirstChild("LoadingCard") and os.clock() < deadline do
			task.wait(0.1)
		end
		if not gui then
			gui = build()
		end
	end)
end

local function suspend(isSuspended: boolean)
	local screen = gui
	if screen then
		screen.Enabled = not isSuspended
	end
end

function WelcomeCard.Init()
	task.spawn(function()
		local deadline = os.clock() + 20 -- wait for the profile before choosing the join flow
		while player:GetAttribute("TutorialDone") == nil and os.clock() < deadline do
			task.wait(0.1)
		end
		if player:GetAttribute("TutorialDone") == true then
			PopupQueue.Request(ID, open, nil, suspend)
		end
	end)
end

return table.freeze(WelcomeCard)
