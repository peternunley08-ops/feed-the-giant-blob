--!strict
-- Wardrobe panel (M23). Pick a preset blob name (two word wheels), an owned hat and a plot
-- theme. There is no text box: the client sends only list indexes and item ids, and the
-- server checks everything. Tapping a locked Robux theme opens its game pass prompt; the
-- server grants it (Wardrobe.luau). Themes with pass id 0 show "(soon)".
-- Fits a 360x640 phone; Gamepad B closes it.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WeeklyLimitedMath = require(ReplicatedStorage.Shared.WeeklyLimitedMath)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

local WardrobeUI = {}

local player = Players.LocalPlayer
local INK = UiStyle.Ink
-- Candy colours: purple = pick me, green = chosen, grey = locked.
local PURPLE, GREEN, GREY = "purple", "green", "grey"

local panel: Frame
local prefix, suffix = 1, 1

local function themePass(item: any): number
	return if item.Robux then (PurchaseConfig.Themes :: any)[item.Robux] or 0 else 0
end

local function text(object: TextLabel | TextButton, color: Color3, maxSize: number)
	object.Font = Enum.Font.FredokaOne
	object.TextScaled = true
	object.TextColor3 = color
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.MinTextSize = 12
	limit.Parent = object
end

local function label(parent: Instance, value: string, height: number, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, height)
	l.LayoutOrder = order
	l.Text = value
	text(l, UiStyle.Text, 20)
	l.Parent = parent
	return l
end

local function button(parent: Instance, value: string, size: UDim2, kind: string): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Text = value
	UiStyle.Candy(b, kind)
	b.Parent = parent
	return b
end

local function ownedSet(): { [string]: boolean }
	local set = {}
	local list = player:GetAttribute("Cosmetics")
	if typeof(list) == "string" then
		for id in string.gmatch(list, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

-- A row with < word > arrows that cycles through one preset word list.
local function wordWheel(
	parent: Instance,
	words: { string },
	order: number,
	get: () -> number,
	set: (number) -> ()
): ()
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 44)
	row.LayoutOrder = order
	row.Parent = parent
	local left = button(row, "<", UDim2.fromOffset(44, 44), PURPLE)
	local right = button(row, ">", UDim2.fromOffset(44, 44), PURPLE)
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.fromScale(1, 0)
	local word = Instance.new("TextLabel")
	word.BackgroundColor3 = Color3.new(1, 1, 1)
	word.Position = UDim2.fromOffset(46, 0)
	word.Size = UDim2.new(1, -92, 1, 0)
	text(word, INK, 20)
	UiStyle.Round(word, 8)
	word.Parent = row
	local function show()
		word.Text = words[get()]
	end
	left.Activated:Connect(function()
		set((get() - 2) % #words + 1)
		show()
	end)
	right.Activated:Connect(function()
		set(get() % #words + 1)
		show()
	end)
	show()
end

local function itemGrid(parent: Instance, order: number, rows: number): Frame
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, rows * 48 - 4)
	grid.LayoutOrder = order
	grid.Parent = parent
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / 3, -4, 0, 44)
	layout.CellPadding = UDim2.fromOffset(4, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	return grid
end

local function build()
	local equip =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.EquipCosmetic) :: RemoteEvent
	local setName =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.SetName) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "Wardrobe"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local toggle = button(gui, "Wardrobe", UDim2.fromOffset(84, 44), PURPLE)
	toggle.Name = "WardrobeToggle"
	local hud = Startup.Wait(gui.Parent, "BlobHUD", "WardrobeUI")
	if hud and hud:IsA("ScreenGui") then
		UiStyle.DockMenu(hud, toggle, "Wardrobe", PURPLE)
	end

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Visible = false
	UiStyle.Card(panel)
	panel.Parent = gui
	-- Keep the panel inside small screens (it shrinks, never overflows).
	local fit = Instance.new("UISizeConstraint")
	fit.MaxSize = Vector2.new(330, 470)
	fit.Parent = panel
	panel.Size = UDim2.fromScale(0.92, 0.84)
	if UiStyle.TouchLayout() then
		UiStyle.FitTouchPanel(panel)
	end
	if hud and hud:IsA("ScreenGui") then
		UiStyle.RegisterPanel(hud, panel)
	end
	local header = UiStyle.Header(panel, "Wardrobe", "purple", function()
		panel.Visible = false
	end)
	header.Position = UDim2.fromOffset(8, 8)
	header.Size = UDim2.new(1, -16, 0, Config.Ui.HeaderPx)

	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(12, 68)
	tabs.Size = UDim2.new(1, -24, 0, 44)
	tabs.Parent = panel
	local hatsTab = button(tabs, "Hats", UDim2.new(0.5, -2, 1, 0), GREEN)
	local themesTab = button(tabs, "Plot theme", hatsTab.Size, PURPLE)
	themesTab.Position = UDim2.new(0.5, 2, 0, 0)

	-- Scrolls, so the Blob-dex hats and themes fit on small phones.
	local body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.new()
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 4
	body.ScrollBarImageColor3 = UiStyle.SubText
	body.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	body.Selectable = false
	body.Position = UDim2.fromOffset(12, 118)
	body.Size = UDim2.new(1, -24, 1, -130)
	body.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body

	local function updateCanvas()
		body.CanvasSize = UDim2.fromOffset(0, list.AbsoluteContentSize.Y)
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas)
	-- Weekly Limited Blob: the server publishes the item name and this week's POP count.
	local limited = label(body, "", 40, 1)
	limited.TextWrapped = true
	local function showLimited()
		local name = player:GetAttribute("LimitedName")
		local pops = player:GetAttribute("LimitedPops")
		local id = player:GetAttribute("LimitedId")
		limited.Visible = typeof(name) == "string" and typeof(pops) == "number"
		if limited.Visible then
			-- Cosmetics is the saved, replicated list of owned items, so a hat that rotates back in reads "yours!".
			local owned = typeof(id) == "string" and ownedSet()[id] == true
			limited.Text =
				WeeklyLimitedMath.Label(name, pops, Config.WeeklyLimited.PopsNeeded, owned)
		end
	end
	for _, attribute in { "LimitedName", "LimitedId", "LimitedPops", "Cosmetics" } do
		player:GetAttributeChangedSignal(attribute):Connect(showLimited)
	end
	showLimited()
	label(body, "Blob name", 20, 2)
	wordWheel(body, Config.NamePrefixes, 3, function()
		return prefix
	end, function(value)
		prefix = value
	end)
	wordWheel(body, Config.NameSuffixes, 4, function()
		return suffix
	end, function(value)
		suffix = value
	end)
	local save = button(body, "Name my blob!", UDim2.new(1, 0, 0, 44), GREEN)
	save.LayoutOrder = 5
	save.Activated:Connect(function()
		setName:FireServer(prefix, suffix)
	end)

	local hint = Instance.new("TextLabel")
	hint.Name = "UnlockHint"
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -10)
	hint.Size = UDim2.new(1, -24, 0, 46)
	hint.BackgroundColor3 = Color3.fromRGB(255, 226, 106)
	hint.TextWrapped = true
	hint.Visible = false
	hint.ZIndex = 10
	text(hint, INK, 18)
	local hintLimit = hint:FindFirstChildOfClass("UITextSizeConstraint")
	if hintLimit then
		hintLimit.MinTextSize = 14
	end
	local hintPad = Instance.new("UIPadding")
	hintPad.PaddingLeft = UDim.new(0, 10)
	hintPad.PaddingRight = UDim.new(0, 10)
	hintPad.PaddingTop = UDim.new(0, 4)
	hintPad.PaddingBottom = UDim.new(0, 4)
	hintPad.Parent = hint
	UiStyle.Round(hint, UiStyle.InnerRadius())
	UiStyle.Outline(hint)
	hint.Parent = panel

	local hintToken = 0
	local function hideHint()
		hintToken += 1
		hint.Visible = false
	end
	local function showHint(item: any)
		SoundFx.Play("NoCoins")
		local how = if typeof(item.How) == "string" and #item.How > 0
			then item.How
			else "Unlock by playing"
		hint.Text = ("🔒 %s: %s"):format(item.Name, how)
		hint.Visible = true
		hintToken += 1
		local token = hintToken
		task.delay(Config.Ui.UnlockHintSeconds, function()
			if hintToken == token then
				hint.Visible = false
			end
		end)
	end
	local function onItemTap(slot: string, item: any)
		if item.Free == true or ownedSet()[item.Id] == true then
			hideHint()
			equip:FireServer(slot, item.Id)
		elseif themePass(item) ~= 0 then
			hideHint()
			MarketplaceService:PromptGamePassPurchase(player, themePass(item))
		else
			showHint(item)
		end
	end

	local hats = itemGrid(body, 7, math.ceil((#Config.Wardrobe.Hats + 1) / 3))
	local none = button(hats, "No hat", UDim2.new(), PURPLE)
	none.LayoutOrder = 0
	none.Activated:Connect(function()
		hideHint()
		equip:FireServer("Hat", "")
	end)
	local hatButtons: { [string]: TextButton } = {}
	for index, hat in Config.Wardrobe.Hats do
		local b = button(hats, hat.Name, UDim2.new(), PURPLE)
		b.LayoutOrder = index
		hatButtons[hat.Id] = b
		b.Activated:Connect(function()
			onItemTap("Hat", hat)
		end)
	end

	local themes = itemGrid(body, 9, math.ceil(#Config.Wardrobe.Themes / 3))
	themes.Visible = false
	local themeButtons: { [string]: TextButton } = {}
	for index, theme in Config.Wardrobe.Themes do
		local item = theme :: any
		local b = button(themes, theme.Name, UDim2.new(), PURPLE)
		b.LayoutOrder = index
		themeButtons[theme.Id] = b
		b.Activated:Connect(function()
			onItemTap("Theme", item)
		end)
		if item.Robux and themePass(item) == 0 then
			b.Text = theme.Name .. " (soon)"
		end
	end

	local function selectThemes(showThemes: boolean)
		hideHint()
		hats.Visible = not showThemes
		themes.Visible = showThemes
		UiStyle.SetKind(hatsTab, if showThemes then PURPLE else GREEN)
		UiStyle.SetKind(themesTab, if showThemes then GREEN else PURPLE)
		body.CanvasPosition = Vector2.zero
	end
	hatsTab.Activated:Connect(function()
		selectThemes(false)
	end)
	themesTab.Activated:Connect(function()
		selectThemes(true)
	end)
	updateCanvas()

	local function refresh()
		local owned = ownedSet()
		local hat = player:GetAttribute("Hat")
		local themeId = player:GetAttribute("Theme")
		UiStyle.SetKind(none, if hat == "" or hat == nil then GREEN else PURPLE)
		none.Text = if hat == "" or hat == nil then "✓ No hat" else "No hat"
		for _, item in Config.Wardrobe.Hats do
			local b = hatButtons[item.Id]
			local has = (item :: any).Free == true or owned[item.Id] == true
			local equipped = hat == item.Id
			UiStyle.SetKind(b, if equipped then GREEN elseif has then PURPLE else GREY)
			b.Text = if equipped
				then "✓ " .. item.Name
				elseif has then item.Name
				else "🔒 " .. item.Name
		end
		for _, item in Config.Wardrobe.Themes do
			local b = themeButtons[item.Id]
			local has = (item :: any).Free == true or owned[item.Id] == true
			local equipped = themeId == item.Id
			UiStyle.SetKind(b, if equipped then GREEN elseif has then PURPLE else GREY)
			if not (item :: any).Robux or themePass(item) ~= 0 then
				b.Text = if equipped
					then "✓ " .. item.Name
					elseif has then item.Name
					else "🔒 " .. item.Name
			end
		end
	end
	for _, attribute in { "Hat", "Theme", "Cosmetics" } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	refresh()

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			hideHint()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB and panel.Visible then
			panel.Visible = false
		end
	end)
end

function WardrobeUI.Init()
	build()
end

return table.freeze(WardrobeUI)
