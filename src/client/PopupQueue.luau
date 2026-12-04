--!strict
-- One center-screen card at a time. Cards that open on their own (the Welcome card, Welcome
-- Back, the daily gift, Invite) ask the queue instead of showing straight away:
--
--   PopupQueue.Request("WelcomeBack", open, isShowing, suspend)  -- open() draws the card
--   PopupQueue.Closed("WelcomeBack")                              -- call when the card goes away
--
-- A card and a panel never share the screen. If an Upgrades, Store, Blob-dex, Wardrobe or
-- Babies panel opens while a card is showing, the queue calls suspend(true): the card hides, drops
-- its controller binding and pauses its timer. When the last panel closes, suspend(false)
-- puts it back where it was. The card keeps its place as the current card meanwhile.
--
-- The queue opens the waiting card with the best priority (Config.PopupQueue.Priority, lower
-- first) about Config.PopupQueue.GapSeconds after the previous one closed. It waits while the
-- tutorial is on its first-POP steps (except Config.PopupQueue.SkipsTutorialWait cards) and while an Upgrades, Store, Blob-dex or Wardrobe panel
-- is open. Client display only: nothing here decides rewards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Tutorial = require(script.Parent.Tutorial)
local UiStyle = require(script.Parent.UiStyle)

local player = Players.LocalPlayer
local settings = Config.PopupQueue
local PRIORITY = settings.Priority :: { [string]: number }
local STALE_SECONDS = settings.StaleSeconds :: { [string]: number }
local SKIPS_TUTORIAL_WAIT = settings.SkipsTutorialWait :: { [string]: boolean }

-- Panels that block cards: ScreenGui name -> panel names inside it.
local BLOCKING_PANELS: { [string]: { [string]: boolean } } = {
	BlobHUD = {
		MorePanel = true,
		UpgradesPanel = true,
		Store = true,
		["Blob-dex"] = true,
		Codes = true,
		DailyButton = true,
		Settings = true,
		Tasks = true,
	},
	Wardrobe = { Panel = true },
	BabiesUI = { Panel = true },
	Shouts = { ShoutsGrid = true },
	BigBangHUD = { Shade = true },
}
type Entry = {
	id: string,
	priority: number,
	requestedAt: number,
	open: () -> (),
	isShowing: (() -> boolean)?,
	suspend: ((boolean) -> ())?,
}

local PopupQueue = {}

local waiting: { [string]: Entry } = {}
local current: Entry? = nil
local suspended = false
-- Set when a suspended card is redrawn: it reopens with open() instead of suspend(false).
local redrawOnResume = false
-- Startup cards arrive over a few frames. Wait StartupGatherSeconds before the first one so
-- the best priority wins, not whichever script ran first.
local lastClosedAt = os.clock() + settings.StartupGatherSeconds - settings.GapSeconds
local openPanels: { [GuiObject]: boolean } = {}
local topPanelChanged = Instance.new("BindableEvent")
local pumping = false
local watching = false

local function priorityOf(id: string): number
	local value = PRIORITY[id]
	return if typeof(value) == "number" then value else math.huge
end

local function isStale(entry: Entry, now: number): boolean
	local limit = STALE_SECONDS[entry.id]
	return typeof(limit) == "number" and now - entry.requestedAt > limit
end

function PopupQueue.IsPanelOpen(): boolean
	return next(openPanels) ~= nil
end

function PopupQueue.IsTopPanelOpen(): boolean
	return PopupQueue.IsPanelOpen()
end

-- Calls callback(isOpen) when the first panel opens or the last panel closes.
function PopupQueue.OnTopPanelChanged(callback: (boolean) -> ()): RBXScriptConnection
	return topPanelChanged.Event:Connect(callback)
end

local bannerStack: Frame?
function PopupQueue.TopBanners(): Frame
	if bannerStack then
		return bannerStack
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TopBanners"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 4
	scroll.Parent = gui

	local stack = Instance.new("Frame")
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Visible = not PopupQueue.IsTopPanelOpen()
	scroll.Visible = stack.Visible
	stack.Parent = scroll
	-- Banners are built in 720p pixels; this grows them with the PC HUD.
	local grow = Instance.new("UIScale")
	grow.Scale = UiStyle.CurrentScale()
	grow.Parent = stack

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = stack

	local function fitStack()
		local rect = UiStyle.TopBannerLayout(
			gui.AbsoluteSize.X,
			gui.AbsoluteSize.Y,
			UserInputService.TouchEnabled,
			UiStyle.TopbarHasStatus()
		)
		-- The auto-sized stack's AbsoluteSize already includes the UIScale (screen pixels).
		local contentHeight = stack.AbsoluteSize.Y
		grow.Scale = UiStyle.CurrentScale()
		stack.Size = UDim2.fromOffset(rect.width / grow.Scale, 0)
		scroll.Position = UDim2.fromOffset(rect.left, rect.top)
		scroll.Size = UDim2.fromOffset(rect.width, math.min(contentHeight, rect.height))
		scroll.CanvasSize = UDim2.fromOffset(0, contentHeight)
		scroll.ScrollingEnabled = contentHeight > rect.height
		scroll.Active = scroll.ScrollingEnabled
		-- Clip only while scrolling so card outlines and pop-in overshoot are not cut off.
		scroll.ClipsDescendants = scroll.ScrollingEnabled
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitStack)
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitStack)
	stack:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitStack)
	UiStyle.OnTopbarChanged(fitStack)
	fitStack()

	bannerStack = stack
	PopupQueue.OnTopPanelChanged(function(open)
		stack.Visible = not open
		scroll.Visible = not open
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return stack
end

-- May this card open now? A SkipsTutorialWait card (the Welcome card) opens before the first-POP hints.
function PopupQueue.MayOpen(id: string, tutorialBlocks: boolean, panelOpen: boolean): boolean
	return not panelOpen and not (tutorialBlocks and SKIPS_TUTORIAL_WAIT[id] ~= true)
end

-- True while the card is showing or waiting its turn.
function PopupQueue.IsQueued(id: string): boolean
	local showing = current
	return waiting[id] ~= nil or (showing ~= nil and showing.id == id)
end

local function best(now: number): Entry?
	local pick: Entry? = nil
	for id, entry in waiting do
		if isStale(entry, now) then
			waiting[id] = nil
		elseif
			pick == nil
			or entry.priority < pick.priority
			or (entry.priority == pick.priority and entry.requestedAt < pick.requestedAt)
		then
			pick = entry
		end
	end
	return pick
end

-- Tells the queue a card went away, so the next one can open after the gap.
function PopupQueue.Closed(id: string)
	local showing = current
	if showing and showing.id == id then
		current = nil
		suspended = false
		redrawOnResume = false
		lastClosedAt = os.clock()
	end
	waiting[id] = nil
end

local function callCard(entry: Entry, what: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("PopupQueue: " .. entry.id .. " failed to " .. what .. ":", err)
	end
end

-- Hides the showing card while a panel is open, and brings it back after.
local function syncSuspended(showing: Entry)
	local suspend = showing.suspend
	local panelOpen = PopupQueue.IsPanelOpen()
	if panelOpen and not suspended then
		suspended = true
		if suspend then
			callCard(showing, "suspend", function()
				suspend(true)
			end)
		end
	elseif not panelOpen and suspended then
		suspended = false
		if redrawOnResume then
			redrawOnResume = false
			callCard(showing, "reopen", showing.open)
		elseif suspend then
			callCard(showing, "resume", function()
				suspend(false)
			end)
		end
	end
end

local function step()
	local now = os.clock()
	local showing = current
	if showing then
		syncSuspended(showing)
		-- A card that hid itself without calling Closed still frees the queue.
		if not suspended and showing.isShowing and not showing.isShowing() then
			PopupQueue.Closed(showing.id)
		end
		return
	end
	if now - lastClosedAt < settings.GapSeconds then
		return
	end
	local entry = best(now)
	if
		not entry
		or not PopupQueue.MayOpen(entry.id, Tutorial.BlocksPopups(), PopupQueue.IsPanelOpen())
	then
		return
	end
	waiting[entry.id] = nil
	current = entry
	local ok, err = pcall(entry.open)
	if not ok then
		warn("PopupQueue: " .. entry.id .. " failed to open:", err)
		current = nil
		lastClosedAt = now
	end
end

local function pump()
	if pumping then
		return
	end
	pumping = true
	task.spawn(function()
		while current ~= nil or next(waiting) ~= nil do
			step()
			task.wait(settings.PollSeconds)
		end
		pumping = false
	end)
end

-- Asks to show a card. A card already showing is redrawn at once (or when its panel closes,
-- if it is suspended); a card already waiting keeps its place but uses the newest functions.
function PopupQueue.Request(
	id: string,
	open: () -> (),
	isShowing: (() -> boolean)?,
	suspend: ((boolean) -> ())?
)
	local showing = current
	if showing and showing.id == id then
		showing.open = open
		showing.isShowing = isShowing
		showing.suspend = suspend
		if suspended and suspend then
			redrawOnResume = true
		else
			open()
		end
		return
	end
	local existing = waiting[id]
	waiting[id] = {
		id = id,
		priority = priorityOf(id),
		requestedAt = if existing then existing.requestedAt else os.clock(),
		open = open,
		isShowing = isShowing,
		suspend = suspend,
	}
	pump()
end

-- Drops a card that no longer needs showing.
function PopupQueue.Cancel(id: string)
	waiting[id] = nil
end

local function watchPanel(panel: Instance)
	if not panel:IsA("GuiObject") then
		return
	end
	local function refresh()
		local wasTop = PopupQueue.IsTopPanelOpen()
		openPanels[panel] = if panel.Visible and panel.Parent then true else nil
		if openPanels[panel] and UserInputService.TouchEnabled then
			for other in openPanels do
				if other ~= panel then
					other.Visible = false
				end
			end
		end
		local nowTop = PopupQueue.IsTopPanelOpen()
		if wasTop ~= nowTop then
			topPanelChanged:Fire(nowTop)
		end
		-- Hide or restore the showing card in the same frame the panel changes.
		local showing = current
		if showing then
			syncSuspended(showing)
		end
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(refresh)
	panel.AncestryChanged:Connect(refresh)
	refresh()
end

local function watchGui(gui: Instance)
	local names = BLOCKING_PANELS[gui.Name]
	if not names or not gui:IsA("ScreenGui") then
		return
	end
	for _, child in gui:GetChildren() do
		if names[child.Name] then
			watchPanel(child)
		end
	end
	gui.ChildAdded:Connect(function(child)
		if names[child.Name] then
			watchPanel(child)
		end
	end)
end

-- Starts watching the panels once. Request works before the panels exist.
local function init()
	if watching then
		return
	end
	watching = true
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		for _, gui in playerGui:GetChildren() do
			watchGui(gui)
		end
		playerGui.ChildAdded:Connect(watchGui)
	end)
end

init()

return table.freeze(PopupQueue)
