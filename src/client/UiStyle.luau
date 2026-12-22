--!strict
-- Candy toy-box look shared by the HUD: chunky ink outline, glossy gradient, dark bottom lip,
-- press bounce, and the left-edge menu dock + "More" popover.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local Settings = Config.Ui
local INK = Color3.fromHex("160F2B")
local MORE_CLOSE_ACTION = "BlobHUD_Close_MorePanel"

export type DockMetrics = {
	left: number,
	top: number,
	cols: number,
	rows: number,
	cell: number,
	width: number,
	height: number,
	clearLeft: number,
}

export type RightStackMetrics = {
	beside: boolean,
	height: number,
	top: number,
	gap: number,
	compact: boolean,
	width: number,
	edge: number,
	boostsHeight: number,
	friendHeight: number,
	inviteHeight: number,
}

export type PanelRect = {
	left: number,
	top: number,
	width: number,
	height: number,
}

type DockSlot = { Order: number, Icon: string, More: boolean?, Attention: boolean? }
local DOCK = (Settings.Dock :: any) :: { [string]: DockSlot }

local PRIMARY_DOCK_SLOTS = 0
local HAS_MORE_SLOTS = false
for _, slot in DOCK do
	if slot.More then
		HAS_MORE_SLOTS = true
	else
		PRIMARY_DOCK_SLOTS += 1
	end
end
local DOCK_SLOT_COUNT = PRIMARY_DOCK_SLOTS + (if HAS_MORE_SLOTS then 1 else 0)

local function dockSpan(count: number, cell: number, gap: number): number
	return count * cell + (count - 1) * gap
end

local UiStyle = {}

-- PC-only HUD scale: grows past 1 from 960x540 (2 at 1080p), up to HudScaleMax, never below 1.
-- Mobile and gamepad keep 1. `pc` is a parameter so layouts stay testable.
function UiStyle.HudScale(viewportW: number, viewportH: number, pc: boolean?): number
	local isPc = if pc ~= nil
		then pc
		else UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	if not isPc or viewportW <= 0 or viewportH <= 0 then
		return 1
	end
	return math.clamp(
		math.min(viewportW / Settings.HudBaseWidthPx, viewportH / Settings.HudBaseHeightPx),
		1,
		Settings.HudScaleMax
	)
end

-- Phone-style layout only while the player is actually using touch. A touchscreen PC
-- with a mouse and keyboard gets the PC layout (TouchEnabled alone is true on those).
function UiStyle.TouchLayout(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- HUD scale for the current window (1 until a camera exists).
function UiStyle.CurrentScale(): number
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	return UiStyle.HudScale(size.X, size.Y)
end

-- Scale a pixel size, rounded so text caps and tiles stay on whole pixels.
function UiStyle.Scaled(px: number, scale: number): number
	return math.floor(px * scale + 0.5)
end

-- A text size or cap at the current PC scale.
-- shortcut: read once when the label is built, so resizing the window keeps the old text size; refresh on AbsoluteSize if players resize a lot.
function UiStyle.Px(px: number): number
	return UiStyle.Scaled(px, UiStyle.CurrentScale())
end

-- A UIScale that grows a right-stack item with the PC HUD; size the item in 720p pixels / Scale.
function UiStyle.GrowWithHud(item: GuiObject): UIScale
	local grow = Instance.new("UIScale")
	grow.Name = "HudGrow"
	grow.Scale = UiStyle.CurrentScale()
	grow.Parent = item
	return grow
end

-- A registered menu panel's scale: the PC HUD scale, shrunk so the panel still fits the window.
function UiStyle.PanelScale(panel: GuiObject): number
	local scale = UiStyle.CurrentScale()
	local grow = panel:FindFirstChild("PanelScale")
	local gui = panel:FindFirstAncestorWhichIsA("LayerCollector")
	if not (grow and grow:IsA("UIScale") and grow.Scale > 0 and gui and gui:IsA("ScreenGui")) then
		return scale
	end
	local base = panel.AbsoluteSize / grow.Scale
	local view = gui.AbsoluteSize
	if base.X <= 0 or base.Y <= 0 then
		return scale
	end
	local fit =
		math.min(view.X * Settings.PanelFitShare / base.X, view.Y * Settings.PanelFitShare / base.Y)
	return math.max(1, math.min(scale, fit))
end

local Motion = Config.UiMotion

-- Ink and Candy (Dec 2026): dusk-violet menus, raised slabs inside them, light text on both.
-- Ink stays the outline and the text on light or gold surfaces.
UiStyle.Ink = INK
UiStyle.Cream = Color3.fromHex("FFF8EA")
UiStyle.Canvas = Color3.fromHex("2D2852")
UiStyle.Raised = Color3.fromHex("3B3566")
UiStyle.RaisedGold = Color3.fromHex("5C4468") -- a slab that marks a prize or premium row
UiStyle.Text = UiStyle.Cream
UiStyle.SubText = Color3.fromHex("CFC6F0")
UiStyle.Font = Enum.Font.FredokaOne

local function pair(top: string, bottom: string): { Color3 }
	return { Color3.fromHex(top), Color3.fromHex(bottom) }
end

-- Top, bottom of each candy gradient (from the design board).
local PALETTE: { [string]: { Color3 } } = {
	gold = pair("FFE26A", "FFB724"),
	green = pair("52E58B", "20B45D"),
	blue = pair("5DC7FF", "278BE6"),
	pink = pair("FF85C0", "E64891"),
	purple = pair("B07CFF", "7842E3"),
	orange = pair("FFB454", "ED7B1C"),
	red = pair("FF708C", "E5355A"),
	grey = pair("D9D2E6", "A79FB8"), -- locked / unavailable
	popFill = pair("6EF79A", "28C968"),
}

function UiStyle.Round(parent: GuiObject, radius: number?): UICorner
	local corner = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0)
	corner.Parent = parent
	return corner
end

-- Concentric corners for a box inset CardPadPx inside a card: same centre as the card's curve,
-- so the gap is even all round (card and child share the stroke width, so it cancels). Floored
-- at half the card radius so the two corners still read as a pair.
-- shortcut: no ease-back to the child's own radius for big pads; add it if a pad nears 2x CardRadius.
function UiStyle.InnerRadius(): number
	return math.max(Settings.CardRadius - Settings.CardPadPx, Settings.CardRadius / 2)
end

function UiStyle.Outline(parent: GuiObject): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = Settings.StrokePx
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- Glossy top-to-bottom fill. lip = hard darker strip at the bottom (the slab's edge).
function UiStyle.SetGradient(gradient: UIGradient, kind: string, lip: boolean?, lipShare: number?)
	local colors = PALETTE[kind]
	local keys = { ColorSequenceKeypoint.new(0, colors[1]) }
	if lip then
		local edge = 1 - (lipShare or Settings.LipShare)
		local shade = colors[2]:Lerp(INK, Settings.LipShade)
		table.insert(keys, ColorSequenceKeypoint.new(edge, colors[2]))
		table.insert(keys, ColorSequenceKeypoint.new(math.min(edge + 0.001, 1), shade))
		table.insert(keys, ColorSequenceKeypoint.new(1, shade))
	else
		table.insert(keys, ColorSequenceKeypoint.new(1, colors[2]))
	end
	gradient.Color = ColorSequence.new(keys)
end

function UiStyle.Gradient(parent: GuiObject, kind: string, lip: boolean?): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	UiStyle.SetGradient(gradient, kind, lip)
	gradient.Parent = parent
	return gradient
end

-- Squash on press, spring back on release. Hover (mouse) and gamepad focus lift the button a
-- little (overhaul 1.4), so a control answers before it is clicked.
-- onPress runs when the button goes down (true) and comes back up (false).
function UiStyle.Bounce(button: GuiButton, onPress: ((boolean) -> ())?)
	local scale = Instance.new("UIScale")
	scale.Name = "PressScale"
	scale.Parent = button
	local hovered = false
	local pressed = false
	local wasPressed = false
	local function settle()
		if onPress and pressed ~= wasPressed then
			wasPressed = pressed
			onPress(pressed)
		end
		local target = if pressed
			then Settings.PressScale
			elseif hovered then Motion.HoverScale
			else 1
		if PopImpact.ReducedMotion() then
			scale.Scale = 1
			return
		end
		local seconds = if pressed then Settings.PressSeconds else Motion.HoverSeconds
		TweenService:Create(
			scale,
			TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = target }
		):Play()
	end
	local function setHover(on: boolean)
		if hovered ~= on then
			hovered = on
			settle()
		end
	end
	button.MouseButton1Down:Connect(function()
		pressed = true
		settle()
	end)
	button.MouseButton1Up:Connect(function()
		pressed = false
		settle()
	end)
	-- Touch has no hover; only a real mouse pointer lifts the button.
	button.MouseEnter:Connect(function()
		setHover(not UserInputService.TouchEnabled or UserInputService.MouseEnabled)
	end)
	button.MouseLeave:Connect(function()
		pressed = false
		hovered = false
		settle()
	end)
	button.SelectionGained:Connect(function()
		setHover(true)
	end)
	button.SelectionLost:Connect(function()
		setHover(false)
	end)
	-- A touch that slides off and lifts never fires MouseButton1Up.
	button.InputEnded:Connect(function()
		if pressed then
			pressed = false
			settle()
		end
	end)
end

local function paintFace(face: TextLabel, kind: string)
	local dark = kind == "gold" or kind == "grey"
	face.TextColor3 = if dark then INK else Color3.new(1, 1, 1)
	face.TextStrokeTransparency = if dark then 1 else 0
end

-- Recolour a candy button (state changes) without fighting its gradient.
function UiStyle.SetKind(button: GuiButton, kind: string)
	local gradient = button:FindFirstChildOfClass("UIGradient")
	local face = button:FindFirstChild("Face")
	if gradient and face and face:IsA("TextLabel") then
		button:SetAttribute("CandyKind", kind)
		UiStyle.SetGradient(gradient, kind, true)
		paintFace(face, kind)
	end
	local icon = button:FindFirstChild("Icon")
	if icon and icon:IsA("TextLabel") then
		paintFace(icon, kind)
	end
end

-- Restyle a TextButton as a candy button. A UIGradient also tints its parent's text, so the
-- caption moves to a child label that follows button.Text.
function UiStyle.Candy(button: TextButton, kind: string)
	if button:FindFirstChild("Face") then
		return -- already candy
	end
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.BackgroundTransparency = 0
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	UiStyle.Round(button, UiStyle.InnerRadius())
	UiStyle.Outline(button)
	button:SetAttribute("CandyKind", kind)
	local gradient = UiStyle.Gradient(button, kind, true)

	local face = Instance.new("TextLabel")
	-- The slab sinks onto its own edge while held: the lip thins and the caption drops with it.
	local rest: UDim2? = nil
	UiStyle.Bounce(button, function(down)
		local current = button:GetAttribute("CandyKind") :: string
		UiStyle.SetGradient(gradient, current, true, if down then Settings.LipPressedShare else nil)
		if down then
			rest = face.Position
			face.Position += UDim2.fromScale(0, Settings.LipShare - Settings.LipPressedShare)
		elseif rest then
			face.Position = rest
			rest = nil
		end
	end)
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.Size = UDim2.fromScale(1, 1 - Settings.LipShare)
	face.Font = UiStyle.Font
	face.TextScaled = true
	face.TextStrokeColor3 = INK
	paintFace(face, kind)
	local limit = Instance.new("UITextSizeConstraint")
	-- shortcut: cap is set once at build time; rebuild on resize if windows change a lot.
	limit.MaxTextSize = 18
	limit.MinTextSize = 14
	limit.Parent = face
	face.Text = button.Text
	face.Parent = button
	button.TextTransparency = 1
	button.TextStrokeTransparency = 1
	button:GetPropertyChangedSignal("Text"):Connect(function()
		face.Text = button.Text
	end)
	-- Global ZIndex draws a lower-Z child under its parent, so the caption tracks the button's Z.
	face.ZIndex = button.ZIndex
	button:GetPropertyChangedSignal("ZIndex"):Connect(function()
		face.ZIndex = button.ZIndex
	end)
end

-- Portrait phones and tall PC windows use one column. Compact layouts put the four
-- primary buttons in a 2x2 block, with More beside them.
function UiStyle.DockLayout(viewportW: number, viewportH: number, touch: boolean): DockMetrics
	local w = if viewportW > 0 then viewportW else (if touch then 844 else 1280)
	local h = if viewportH > 0 then viewportH else (if touch then 340 else 720)
	local left = Settings.DockEdgePx
	local gap = Settings.DockGapPx
	if touch then
		local cell = Settings.DockTouchPx
		local landscapeCompact = h < Settings.DockCompactHeightPx
			and w >= Settings.DockLandscapeWidthPx
		local cols = if landscapeCompact then math.ceil(DOCK_SLOT_COUNT / 2) else 1
		local rows = math.ceil(DOCK_SLOT_COUNT / cols)
		local width = dockSpan(cols, cell, gap)
		local height = dockSpan(rows, cell, gap)
		return {
			left = left,
			top = Settings.DockTopPx,
			cols = cols,
			rows = rows,
			cell = cell,
			width = width,
			height = height,
			clearLeft = left + width + gap,
		}
	end
	local scale = UiStyle.HudScale(viewportW, viewportH)
	local cell = UiStyle.Scaled(Settings.DockTilePx, scale)
	gap = UiStyle.Scaled(gap, scale)
	local columnHeight = dockSpan(DOCK_SLOT_COUNT, cell, gap)
	local availH = h - Settings.DockPcChatClearPx
	-- Short PC windows keep the dock to two rows to free space for bottom-left chat.
	local rows = if availH >= columnHeight + left then DOCK_SLOT_COUNT else 2
	local cols = math.ceil(DOCK_SLOT_COUNT / rows)
	local height = dockSpan(rows, cell, gap)
	local width = dockSpan(cols, cell, gap)
	local top =
		math.clamp(math.floor((availH - height) * 0.5), left, math.max(left, h - height - left))
	return {
		left = left,
		top = top,
		cols = cols,
		rows = rows,
		cell = cell,
		width = width,
		height = height,
		clearLeft = left + width + gap,
	}
end

local function utilityHeight(
	gap: number,
	friendHeight: number,
	inviteHeight: number,
	boostsHeight: number,
	S: (number) -> number
): number
	return boostsHeight + friendHeight + inviteHeight + S(Settings.DropOddsToggleHeightPx) + 3 * gap
end

-- Rects use ScreenGui's safe-area coordinates, shared by the HUD and banner ScreenGuis.
function UiStyle.RightHudLayout(viewportW: number, viewportH: number)
	local w = if viewportW > 0 then viewportW else 1280
	local h = if viewportH > 0 then viewportH else 720
	local s = UiStyle.HudScale(w, h)
	local function S(px: number): number
		return UiStyle.Scaled(px, s)
	end
	local right = w - Settings.RightStackEdgePx
	local gap = S(Settings.HudGapPx)
	local function pill(width: number, top: number, height: number): PanelRect
		return { left = right - width, top = top, width = width, height = height }
	end
	local top = Settings.HudTopPx
	local pillW = S(Settings.HudPillWidthPx)
	local trackerLeft = right - S(Settings.HudProgressWidthPx)
	local rowW = 2 * pillW + gap
	-- Clear the widest left dock (touch grid or PC block), whichever device this is.
	local dockClear = math.max(
		UiStyle.DockLayout(w, h, true).clearLeft,
		UiStyle.DockLayout(w, h, false).clearLeft
	)
	local rowMaxLeft = trackerLeft - gap - rowW
	-- Short landscape puts the utility stack beside the quest column; it must stay under the row.
	local besideStackTop = h
		- Settings.RightStackEdgePx
		- utilityHeight(
			S(Settings.RightStackCompactGapPx),
			S(Settings.FriendChipCompactHeightPx),
			S(Settings.InviteToastCompactHeightPx),
			S(Settings.CloseButtonPx),
			S
		)
	if
		w >= Settings.DockLandscapeWidthPx
		and dockClear <= rowMaxLeft
		and top + S(Settings.CloseButtonPx) + gap <= besideStackTop
	then
		-- Wide screens: coins + POP in one row along the top (centred, kept between the dock and
		-- the quest column); quest tracker and Next world stack in the top-right corner.
		local rowLeft = math.clamp(math.floor((w - rowW) * 0.5), dockClear, rowMaxLeft)
		local rowH = S(Settings.CloseButtonPx)
		local coinH = S(Settings.HudCoinHeightPx)
		local tracker = pill(S(Settings.HudProgressWidthPx), top, S(Settings.HudTrackerHeightPx))
		return {
			coins = {
				left = rowLeft,
				top = top + math.floor((rowH - coinH) * 0.5),
				width = pillW,
				height = coinH,
			},
			pop = { left = rowLeft + pillW + gap, top = top, width = pillW, height = rowH },
			tracker = tracker,
			nextWorld = pill(
				S(Settings.HudProgressWidthPx),
				tracker.top + tracker.height + gap,
				S(Settings.HudWorldHeightPx)
			),
		}
	end
	local coins = pill(pillW, top, S(Settings.HudCoinHeightPx))
	local pop = pill(pillW, coins.top + coins.height + gap, S(Settings.CloseButtonPx))
	local progressTop = pop.top + pop.height + gap
	if w < Settings.DockLandscapeWidthPx then
		local stackHeight = utilityHeight(
			S(Settings.RightStackGapPx),
			S(Settings.FriendChipHeightPx),
			S(Settings.InviteToastHeightPx),
			S(Settings.CloseButtonPx),
			S
		)
		local tail = S(Settings.HudTrackerHeightPx)
			+ S(Settings.HudWorldHeightPx)
			+ 2 * gap
			+ stackHeight
			+ Settings.DropOddsPanelHeightPx
			+ Settings.RightStackEdgePx
			+ Settings.DropOddsGapPx
		local midTop = math.max(
			progressTop + Settings.HudPortraitBannerSpacePx,
			math.floor(h * Settings.HudPortraitProgressScale)
		)
		progressTop = math.clamp(midTop, progressTop, math.max(progressTop, h - tail))
	else
		progressTop = math.max(progressTop, math.floor(h * Settings.HudProgressScale))
	end
	local tracker =
		pill(S(Settings.HudProgressWidthPx), progressTop, S(Settings.HudTrackerHeightPx))
	local nextWorld = pill(
		S(Settings.HudProgressWidthPx),
		tracker.top + tracker.height + gap,
		S(Settings.HudWorldHeightPx)
	)
	return { coins = coins, pop = pop, tracker = tracker, nextWorld = nextWorld }
end

type HudSlot = "coins" | "pop" | "tracker" | "nextWorld"
type TopbarSlot = HudSlot | "feedback"

-- `scale` is the HUD scale: past HudScaleTopbarMin the status pills no longer fit the 44 px
-- topbar, so only Feedback stays here and RightHudLayout draws the rest below it.
function UiStyle.TopbarHudLayout(
	width: number,
	height: number,
	scale: number?
): { [TopbarSlot]: PanelRect }
	local gap = Settings.HudGapPx
	local rects: { [TopbarSlot]: PanelRect } = {}
	local statusFits = (scale or 1) < Settings.HudScaleTopbarMin
	if
		height < Settings.TopbarMinHeightPx
		or width < Settings.TopbarCoinWidthPx + Settings.TopbarPopWidthPx + 3 * gap
	then
		return rects
	end

	-- Match Roblox's 44 px topbar controls while leaving room for the 3 px ink outline on shorter mobile bars.
	local stroke = Settings.StrokePx
	local padY = if height >= Settings.TopbarMinHeightPx + 2 * stroke then stroke else 0
	local pillH = math.min(Settings.CloseButtonPx, height - 2 * padY)
	local top = math.max(0, math.floor((height - pillH) * 0.5))

	local slots = {
		{
			slot = "coins" :: TopbarSlot,
			width = if statusFits then Settings.TopbarCoinWidthPx else 0,
		},
		{ slot = "pop" :: TopbarSlot, width = if statusFits then Settings.TopbarPopWidthPx else 0 },
		{
			slot = "tracker" :: TopbarSlot,
			width = if statusFits then Settings.TopbarTrackerWidthPx else 0,
		},
		{
			slot = "nextWorld" :: TopbarSlot,
			width = if statusFits then Settings.TopbarWorldWidthPx else 0,
		},
		{
			slot = "feedback" :: TopbarSlot,
			width = math.min(Settings.TopbarFeedbackWidthPx, pillH),
		},
	}
	local left = gap
	for _, entry in slots do
		if entry.width <= 0 then
			continue
		end
		if left + entry.width + gap > width then
			break
		end
		rects[entry.slot] = {
			left = left,
			top = top,
			width = entry.width,
			height = pillH,
		}
		left += entry.width + gap
	end
	return rects
end

local topbarGui: ScreenGui?
local topbarChanged = Instance.new("BindableEvent")
local function topbar(parent: Instance): ScreenGui
	if topbarGui then
		return topbarGui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BlobStatusTopbar"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	gui.Parent = parent
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		topbarChanged:Fire()
	end)
	topbarGui = gui
	topbarChanged:Fire()
	return gui
end

local hudScaleNow = UiStyle.CurrentScale

function UiStyle.TopbarHasStatus(): boolean
	if not topbarGui then
		return false
	end
	local size = topbarGui.AbsoluteSize
	return UiStyle.TopbarHudLayout(size.X, size.Y, hudScaleNow()).coins ~= nil
end

function UiStyle.OnTopbarChanged(callback: () -> ()): RBXScriptConnection
	return topbarChanged.Event:Connect(callback)
end

function UiStyle.BindRightHud(gui: ScreenGui, item: GuiObject, slot: HudSlot)
	local bar = topbar(assert(gui.Parent, "Parent the HUD before binding its status items"))
	local function place()
		local size = bar.AbsoluteSize
		local topRect = UiStyle.TopbarHudLayout(size.X, size.Y, hudScaleNow())[slot]
		local rect = topRect or UiStyle.RightHudLayout(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)[slot]
		item.Parent = if topRect then bar else gui
		item.Position = UDim2.fromOffset(rect.left, rect.top)
		item.Size = UDim2.fromOffset(rect.width, rect.height)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	-- Switching between keyboard/mouse and gamepad or touch changes the PC scale live.
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	place()
end

function UiStyle.BindTopbarFeedback(gui: ScreenGui, button: TextButton, moreButton: TextButton)
	local bar = topbar(assert(gui.Parent, "Parent the HUD before binding Feedback"))
	button.Parent = bar
	local function place()
		local size = bar.AbsoluteSize
		local rect = UiStyle.TopbarHudLayout(size.X, size.Y, hudScaleNow()).feedback
		button.Visible = rect ~= nil
		moreButton.Visible = rect == nil
		if rect then
			button.Position = UDim2.fromOffset(rect.left, rect.top)
			button.Size = UDim2.fromOffset(rect.width, rect.height)
		end
	end
	bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	place()
end

function UiStyle.RightStackLayout(viewportW: number, viewportH: number): RightStackMetrics
	local compact = viewportH > 0 and viewportH < Settings.RightStackShortPx
	local beside = compact and viewportW >= Settings.DockLandscapeWidthPx
	local s = UiStyle.HudScale(viewportW, viewportH)
	local function S(px: number): number
		return UiStyle.Scaled(px, s)
	end
	local gap = S(if compact then Settings.RightStackCompactGapPx else Settings.RightStackGapPx)
	local friendHeight =
		S(if compact then Settings.FriendChipCompactHeightPx else Settings.FriendChipHeightPx)
	local inviteHeight =
		S(if compact then Settings.InviteToastCompactHeightPx else Settings.InviteToastHeightPx)
	local boostsHeight = S(Settings.CloseButtonPx)
	local height = utilityHeight(gap, friendHeight, inviteHeight, boostsHeight, S)
	local world = UiStyle.RightHudLayout(viewportW, viewportH).nextWorld
	return {
		beside = beside,
		height = height,
		top = if beside
			then math.max(Settings.HudTopPx, viewportH - height - Settings.RightStackEdgePx)
			else world.top + world.height + S(Settings.HudGapPx),
		gap = gap,
		compact = compact,
		width = S(if beside then Settings.RightStackCompactWidthPx else Settings.RightStackWidthPx),
		edge = Settings.RightStackEdgePx
			+ (if beside then world.width + S(Settings.HudGapPx) else 0),
		boostsHeight = boostsHeight,
		friendHeight = friendHeight,
		inviteHeight = inviteHeight,
	}
end

function UiStyle.TopBannerLayout(
	w: number,
	h: number,
	touch: boolean,
	topbarActive: boolean?
): PanelRect
	local hud = UiStyle.RightHudLayout(w, h)
	local narrow = w < Settings.DockLandscapeWidthPx
	local left = UiStyle.DockLayout(w, h, touch).clearLeft
	local right = if narrow or topbarActive
		then w - Settings.RightStackEdgePx
		else hud.tracker.left - Settings.HudGapPx
	local width = math.max(
		0,
		math.min(UiStyle.Scaled(Settings.HudBannerMaxWidthPx, UiStyle.HudScale(w, h)), right - left)
	)
	-- Banners sit at the top edge once Coins/POP move into Roblox's topbar, else under the coin row.
	local rowOnTop = not topbarActive and hud.pop.left + hud.pop.width <= hud.tracker.left
	local top = if topbarActive
		then Settings.BannerTopPx
		elseif narrow or rowOnTop then hud.pop.top + hud.pop.height + Settings.HudGapPx
		else Settings.BannerTopPx
	local stack = UiStyle.RightStackLayout(w, h)
	return {
		left = math.max(left, math.min((w - width) * 0.5, right - width)),
		top = top,
		width = width,
		height = if stack.beside then math.max(0, stack.top - top - 8) else math.huge,
	}
end

-- The odds popover stays left of the utility stack or below it when the viewport is narrow.
function UiStyle.DropOddsPanelLayout(
	viewportW: number,
	viewportH: number,
	touch: boolean,
	rightStackBottom: number
): PanelRect
	local w = if viewportW > 0 then viewportW else 1280
	local h = if viewportH > 0 then viewportH else 720
	local dock = UiStyle.DockLayout(w, h, touch)
	local stack = UiStyle.RightStackLayout(w, h)
	local edge = Settings.RightStackEdgePx
	local gap = Settings.DropOddsGapPx
	local scale = UiStyle.HudScale(w, h)
	local panelW = UiStyle.Scaled(Settings.DropOddsPanelWidthPx, scale)
	local panelH = UiStyle.Scaled(Settings.DropOddsPanelHeightPx, scale)
	local maxTop = math.max(edge, h - panelH - edge)
	local leftOfStack = w - stack.edge - stack.width - gap
	-- Reserve the bottom 124 px for small-phone THROW/Jump controls in safe-area coordinates.
	local belowTop = math.min(rightStackBottom + gap, maxTop)
	local moveLeft = touch and leftOfStack > edge and belowTop + panelH > h - 124
	if stack.beside or leftOfStack >= panelW + edge or moveLeft then
		local width = math.min(panelW, leftOfStack - edge)
		local left = leftOfStack - width
		local minTop = if left < dock.clearLeft
			then math.min(maxTop, dock.top + dock.height + gap)
			else edge
		local targetTop = if stack.beside then minTop else rightStackBottom - panelH
		local top = math.clamp(targetTop, minTop, maxTop)
		return { left = left, top = top, width = width, height = panelH }
	end

	local width = math.min(panelW, w - dock.clearLeft - edge)
	return { left = w - edge - width, top = belowTop, width = width, height = panelH }
end

local function surface(frame: GuiObject, color: Color3)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0
	UiStyle.Round(frame, Settings.CardRadius)
	UiStyle.Outline(frame)
end

-- Dusk menu card with the ink outline. Text straight on it uses UiStyle.Text or SubText.
function UiStyle.Card(frame: GuiObject)
	surface(frame, UiStyle.Canvas)
end

-- A lighter dusk card that sits inside a Card. Same text colors.
function UiStyle.Slab(frame: GuiObject)
	surface(frame, UiStyle.Raised)
end

-- Cream card for speech bubbles and highlights. Text on it uses UiStyle.Ink.
function UiStyle.Paper(frame: GuiObject)
	surface(frame, UiStyle.Cream)
end

-- Dock tile: candy button with big icon above a compact caption.
local function dockTile(button: TextButton, kind: string, icon: string)
	button.AnchorPoint = Vector2.zero
	button.Position = UDim2.new()
	UiStyle.Candy(button, kind)
	local face = button:FindFirstChild("Face")
	if button:FindFirstChild("Icon") or not (face and face:IsA("TextLabel")) then
		return
	end
	local body = 1 - Settings.LipShare
	face.Position = UDim2.fromScale(0.04, body * 0.6)
	face.Size = UDim2.fromScale(0.92, body * 0.4)
	local limit = face:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = 12
		limit.MinTextSize = 8
	end
	local glyph = Instance.new("TextLabel")
	glyph.Name = "Icon"
	glyph.BackgroundTransparency = 1
	glyph.Position = UDim2.fromScale(0, 0.04)
	glyph.Size = UDim2.fromScale(1, body * 0.56)
	glyph.Font = UiStyle.Font
	glyph.Text = icon
	glyph.TextScaled = true
	glyph.TextStrokeColor3 = INK
	paintFace(glyph, kind)
	glyph.ZIndex = button.ZIndex
	button:GetPropertyChangedSignal("ZIndex"):Connect(function()
		glyph.ZIndex = button.ZIndex
	end)
	glyph.Parent = button
end

type DockState = {
	dock: Frame,
	grid: UIGridLayout,
	moreToggle: TextButton,
	morePanel: Frame,
	moreScroll: ScrollingFrame,
	badge: TextLabel,
	moreItems: { { button: TextButton, attention: boolean } },
	panels: { [GuiObject]: boolean },
	refresh: () -> (),
}

local dockStates: { [ScreenGui]: DockState } = {}

local function getState(hud: ScreenGui): DockState
	local existing = dockStates[hud]
	if existing then
		return existing
	end

	local dock = Instance.new("Frame")
	dock.Name = "MenuDock"
	dock.BackgroundTransparency = 1
	dock.ZIndex = 4
	local grid = Instance.new("UIGridLayout")
	grid.FillDirection = Enum.FillDirection.Vertical
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellPadding = UDim2.fromOffset(Settings.DockGapPx, Settings.DockGapPx)
	grid.Parent = dock
	dock.Parent = hud

	local moreToggle = Instance.new("TextButton")
	moreToggle.Name = "MoreToggle"
	moreToggle.Text = "More"
	moreToggle.LayoutOrder = PRIMARY_DOCK_SLOTS + 1
	moreToggle.ZIndex = 4
	dockTile(moreToggle, "blue", "⋯")
	moreToggle.Parent = dock

	local badge = Instance.new("TextLabel")
	badge.Name = "AttentionBadge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 4, 0, -4)
	badge.Size = UDim2.fromOffset(18, 18)
	badge.BackgroundColor3 = Color3.fromHex("FF4769")
	badge.Font = UiStyle.Font
	badge.Text = "!"
	badge.TextScaled = true
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.ZIndex = 6
	badge.Visible = false
	UiStyle.Round(badge)
	UiStyle.Outline(badge)
	badge.Parent = moreToggle

	local pad = Settings.CardPadPx
	local morePanel = Instance.new("Frame")
	morePanel.Name = "MorePanel"
	morePanel.Visible = false
	morePanel.Active = true
	morePanel.ZIndex = 8
	UiStyle.Card(morePanel)
	morePanel.Parent = hud

	local strokeInset = Settings.StrokePx
	local moreScroll = Instance.new("ScrollingFrame")
	moreScroll.Name = "MoreScroll"
	moreScroll.BackgroundTransparency = 1
	moreScroll.BorderSizePixel = 0
	moreScroll.Position = UDim2.fromOffset(pad, pad)
	moreScroll.Size = UDim2.new(1, -2 * pad, 1, -2 * pad)
	moreScroll.CanvasSize = UDim2.new()
	moreScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	moreScroll.ScrollBarThickness = 4
	moreScroll.ScrollBarImageColor3 = UiStyle.SubText
	moreScroll.ZIndex = 9
	moreScroll.Parent = morePanel

	local scrollPad = Instance.new("UIPadding")
	scrollPad.PaddingTop = UDim.new(0, strokeInset)
	scrollPad.PaddingBottom = UDim.new(0, strokeInset)
	scrollPad.PaddingLeft = UDim.new(0, strokeInset)
	scrollPad.PaddingRight = UDim.new(0, strokeInset)
	scrollPad.Parent = moreScroll

	local moreGrid = Instance.new("UIGridLayout")
	moreGrid.CellSize = UDim2.fromOffset(Settings.MoreCellWidthPx, Settings.MoreCellHeightPx)
	moreGrid.CellPadding = UDim2.fromOffset(Settings.DockGapPx, Settings.DockGapPx)
	moreGrid.SortOrder = Enum.SortOrder.LayoutOrder
	moreGrid.Parent = moreScroll

	local state: DockState = {
		dock = dock,
		grid = grid,
		moreToggle = moreToggle,
		morePanel = morePanel,
		moreScroll = moreScroll,
		badge = badge,
		moreItems = {},
		panels = {},
		refresh = function() end,
	}

	local function refresh()
		local size = hud.AbsoluteSize
		local m = UiStyle.DockLayout(size.X, size.Y, UiStyle.TouchLayout())
		dock.Position = UDim2.fromOffset(m.left, m.top)
		dock.Size = UDim2.fromOffset(m.width, m.height)
		grid.CellSize = UDim2.fromOffset(m.cell, m.cell)
		grid.FillDirectionMaxCells = m.rows

		local visibleCount = 0
		local attention = false
		for _, entry in state.moreItems do
			if entry.button.Parent == moreScroll and entry.button.Visible then
				visibleCount += 1
				if entry.attention and entry.button:GetAttribute("NeedsAttention") ~= false then
					attention = true
				end
			end
		end
		moreToggle.Visible = visibleCount > 0
		badge.Visible = attention and not morePanel.Visible
		UiStyle.SetKind(moreToggle, if morePanel.Visible or attention then "gold" else "blue")

		local cols = math.min(Settings.MoreCols, math.max(1, visibleCount))
		local rows = math.max(1, math.ceil(visibleCount / Settings.MoreCols))
		local contentW = cols * Settings.MoreCellWidthPx
			+ (cols - 1) * Settings.DockGapPx
			+ 2 * strokeInset
		local contentH = rows * Settings.MoreCellHeightPx
			+ (rows - 1) * Settings.DockGapPx
			+ 2 * strokeInset
		local cardH = math.min(Settings.MoreMaxHeightPx, contentH + 2 * pad)
		local needsScroll = contentH + 2 * pad > Settings.MoreMaxHeightPx
		local cardW = contentW + 2 * pad + (if needsScroll then 6 else 0)
		moreScroll.CanvasSize = UDim2.fromOffset(0, contentH)
		morePanel.Size = UDim2.fromOffset(cardW, cardH)
		local hudH = if size.Y > 0 then size.Y else 340
		local clampedTop = math.clamp(m.top, 8, math.max(8, hudH - cardH - 8))
		morePanel.Position = UDim2.fromOffset(m.clearLeft, clampedTop)
	end
	state.refresh = refresh

	local function closeMore()
		if not morePanel.Visible then
			return
		end
		local selected = GuiService.SelectedObject
		morePanel.Visible = false
		if selected and selected:IsDescendantOf(morePanel) and moreToggle.Visible then
			GuiService.SelectedObject = moreToggle
		end
	end

	morePanel:GetPropertyChangedSignal("Visible"):Connect(function()
		refresh()
		if morePanel.Visible then
			for panel in state.panels do
				panel.Visible = false
			end
			ContextActionService:BindActionAtPriority(MORE_CLOSE_ACTION, function(_, inputState)
				if inputState ~= Enum.UserInputState.Begin or GuiService.MenuIsOpen then
					return Enum.ContextActionResult.Pass
				end
				closeMore()
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction(MORE_CLOSE_ACTION)
		end
	end)

	moreToggle.Activated:Connect(function()
		morePanel.Visible = not morePanel.Visible
	end)

	-- Tap outside MorePanel dismisses it without blocking world taps (food throws still land).
	UserInputService.InputBegan:Connect(function(input)
		if
			not morePanel.Visible
			or (
				input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch
			)
		then
			return
		end
		local playerGui = hud.Parent
		if not playerGui or not playerGui:IsA("BasePlayerGui") then
			return
		end
		local hits = playerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
		if not table.find(hits, morePanel) and not table.find(hits, moreToggle) then
			task.defer(closeMore)
		end
	end)

	hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	hud.Destroying:Connect(function()
		ContextActionService:UnbindAction(MORE_CLOSE_ACTION)
		dockStates[hud] = nil
	end)
	dockStates[hud] = state
	refresh()
	return state
end

-- Register a menu panel so opening one closes the More popover and any other open menu panel.
function UiStyle.RegisterPanel(hud: ScreenGui, panel: GuiObject)
	local state = getState(hud)
	if state.panels[panel] then
		return
	end
	state.panels[panel] = true
	-- Menu panels grow with the PC window like the HUD (1 on touch and at 1280x720).
	-- Full-screen shades (Big Bang) already fill the window and are left alone.
	if panel.Size ~= UDim2.fromScale(1, 1) then
		local grow = Instance.new("UIScale")
		grow.Name = "PanelScale" -- StoreUI's pop-in animates this same scale
		grow.Scale = 1
		grow.Parent = panel
		-- Deferred so AbsoluteSize has settled before PanelScale reads it.
		local fit = 1 -- last size PanelScale settled on
		local pop: Tween? = nil
		local function refit()
			task.defer(function()
				if pop then
					return -- the open pop is already heading to the fresh fit
				end
				fit = UiStyle.PanelScale(panel)
				grow.Scale = fit
			end)
		end
		-- Open pop (overhaul 1.3): grow from PanelPopFrom to the fitted size. A panel that
		-- shrinks this UIScale itself before showing (StoreUI) keeps its own pop.
		local function open()
			if grow.Scale < fit * 0.99 or PopImpact.ReducedMotion() then
				refit()
				return
			end
			grow.Scale = fit * Motion.PanelPopFrom -- no full-size frame before the pop starts
			task.defer(function()
				if not panel.Visible then
					return
				end
				fit = UiStyle.PanelScale(panel)
				if pop then
					pop:Cancel()
				end
				grow.Scale = fit * Motion.PanelPopFrom
				local tween = TweenService:Create(
					grow,
					TweenInfo.new(
						Motion.PanelPopSeconds,
						Enum.EasingStyle.Back,
						Enum.EasingDirection.Out
					),
					{ Scale = fit }
				)
				pop = tween
				tween.Completed:Connect(function()
					if pop == tween then
						pop = nil
						refit() -- catches a window resize that happened mid-pop
					end
				end)
				tween:Play()
			end)
		end
		refit()
		hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
		panel:GetPropertyChangedSignal("Visible"):Connect(function()
			if panel.Visible then
				open()
			elseif pop then
				pop:Cancel()
				pop = nil
				grow.Scale = fit
			end
		end)
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			return
		end
		state.morePanel.Visible = false
		for other in state.panels do
			if other ~= panel and other.Visible then
				other.Visible = false
			end
		end
	end)
	panel.Destroying:Connect(function()
		state.panels[panel] = nil
	end)
end

-- Put a menu toggle on the left dock (or inside its "More" popover) by its Config.Ui.Dock id.
function UiStyle.DockMenu(hud: ScreenGui, button: TextButton, id: string, kind: string)
	local slot = DOCK[id]
	assert(slot, `Config.Ui.Dock has no {id}`)
	local state = getState(hud)
	button.LayoutOrder = slot.Order
	if slot.More then
		button.ZIndex = 10
		dockTile(button, kind, slot.Icon)
		button.Parent = state.moreScroll
		table.insert(state.moreItems, { button = button, attention = slot.Attention == true })
		button:GetPropertyChangedSignal("Visible"):Connect(state.refresh)
		button:GetAttributeChangedSignal("NeedsAttention"):Connect(state.refresh)
		button.Activated:Connect(function()
			state.morePanel.Visible = false
		end)
		state.refresh()
	else
		button.ZIndex = 4
		dockTile(button, kind, slot.Icon)
		button.Parent = state.dock
		button.Activated:Connect(function()
			state.morePanel.Visible = false
		end)
	end
end

-- Returns MoreToggle when a secondary button's popover is closed, so Gamepad B never focuses a hidden tile.
function UiStyle.FocusDockToggle(hud: ScreenGui, toggle: GuiButton): GuiButton
	local state = dockStates[hud]
	if
		state
		and toggle:IsDescendantOf(state.morePanel)
		and not state.morePanel.Visible
		and state.moreToggle.Visible
	then
		return state.moreToggle
	end
	return toggle
end

-- Horizontal pixel offset right of the left dock, so adjacent popovers (Shouts) never overlap it.
function UiStyle.DockClearLeft(hud: ScreenGui): number
	local size = hud.AbsoluteSize
	return UiStyle.DockLayout(size.X, size.Y, UiStyle.TouchLayout()).clearLeft
end

-- Touch panels center in the open space right of the left dock, updating if the screen rotates.
function UiStyle.FitTouchPanel(panel: GuiObject)
	local function apply()
		local screen = panel:FindFirstAncestorOfClass("ScreenGui")
		local size = if screen then screen.AbsoluteSize else Vector2.new(844, 340)
		local m = UiStyle.DockLayout(size.X, size.Y, true)
		local side = Settings.TouchPanelBottomPx
		local top = Settings.TouchPanelTopPx
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		panel.Position =
			UDim2.new(0.5, math.floor(m.clearLeft * 0.5), 0.5, math.floor((top - side) * 0.5))
		panel.Size = UDim2.new(1, -(m.clearLeft + side * 2), 1, -(top + side))
	end
	task.defer(function()
		apply()
		local screen = panel:FindFirstAncestorOfClass("ScreenGui")
		if screen then
			screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
		end
	end)
	apply()
end

-- Hard-edged stripes: each band is a clear stop pair and a faint stop pair.
local BAND_FADE = (function(): NumberSequence
	local count = Settings.HeaderBands
	local keys = {}
	for i = 0, count * 2 - 1 do
		local faint = if i % 2 == 0 then 1 else Settings.HeaderBandFade
		local from, to = i / (count * 2), (i + 1) / (count * 2)
		table.insert(keys, NumberSequenceKeypoint.new(if i == 0 then 0 else from + 0.001, faint))
		table.insert(keys, NumberSequenceKeypoint.new(to, faint))
	end
	return NumberSequence.new(keys)
end)()

-- Glossy coloured title strip with a big round red X. Caller places it and keeps a reference
-- to the returned label if the title changes.
function UiStyle.Header(
	parent: Instance,
	title: string,
	kind: string,
	onClose: () -> ()
): (Frame, TextLabel)
	local strip = Instance.new("Frame")
	strip.Name = "Header"
	strip.Size = UDim2.new(1, 0, 0, Settings.HeaderPx)
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.ZIndex = 4
	UiStyle.Round(strip, UiStyle.InnerRadius())
	UiStyle.Outline(strip)
	UiStyle.Gradient(strip, kind)

	-- Faint diagonal candy bands. The text is drawn above them.
	local bands = Instance.new("Frame")
	bands.Name = "Bands"
	bands.Size = UDim2.fromScale(1, 1)
	bands.BackgroundColor3 = Color3.new(1, 1, 1)
	bands.BorderSizePixel = 0
	bands.ZIndex = 4
	UiStyle.Round(bands, UiStyle.InnerRadius())
	local bandFade = Instance.new("UIGradient")
	bandFade.Rotation = 20
	bandFade.Transparency = BAND_FADE
	bandFade.Parent = bands
	bands.Parent = strip

	local text = Instance.new("TextLabel")
	text.Name = "Title"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(12, 0)
	text.Size = UDim2.new(1, -(Settings.CloseButtonPx + 24), 1, 0)
	text.Font = UiStyle.Font
	text.Text = title
	text.TextScaled = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = INK
	text.TextStrokeTransparency = 0
	text.ZIndex = 5
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 26
	limit.MinTextSize = 12
	limit.Parent = text
	text.Parent = strip

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -4, 0.5, 0)
	close.Size = UDim2.fromOffset(Settings.CloseButtonPx, Settings.CloseButtonPx)
	close.Text = "X"
	close.ZIndex = 5
	UiStyle.Candy(close, "red")
	UiStyle.Round(close) -- full radius: a circle
	close.Activated:Connect(onClose)
	close.Parent = strip

	strip.Parent = parent
	return strip, text
end

return table.freeze(UiStyle)
