--!strict
--[[
Compact "Boosts" pill (issue #72, decluttered in #264): shows active total multipliers as one
small top-right pill (e.g. "⚡ Growth ×2 · Coins ×1.5"), hidden when all multipliers are 1 or a
menu panel is open. Tapping the pill toggles the source breakdown underneath it.
Also hosts the shared top-right stack (`RightStack`) so the friend chip and Invite toast stack
below or beside the right-edge progress cards.
Display only: the server owns every reward and publishes BoostsJson.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local PopupQueue = require(script.Parent.PopupQueue)
local UiStyle = require(script.Parent.UiStyle)

local player = Players.LocalPlayer
local BoostsChip = {}

local ROW_HEIGHT = 16
local MAX_ROWS = 4
local GOLD = Color3.fromRGB(255, 214, 92)

local sharedGui: ScreenGui? = nil
local sharedStack: Frame? = nil

function BoostsChip.RightStack(): (Frame, ScreenGui)
	if sharedStack and sharedGui then
		return sharedStack, sharedGui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BoostsHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local stack = Instance.new("Frame")
	stack.Name = "RightStack"
	stack.Size = UDim2.fromOffset(Config.Ui.RightStackWidthPx, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, Config.Ui.RightStackGapPx)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = stack

	local function placeStack()
		local m = UiStyle.RightStackLayout(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		stack.AnchorPoint = Vector2.new(1, if m.beside then 1 else 0)
		stack.Position = UDim2.new(1, -m.edge, 0, m.top + (if m.beside then m.height else 0))
		stack.Size = UDim2.fromOffset(m.width, 0)
		layout.Padding = UDim.new(0, m.gap)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeStack)
	placeStack()

	sharedGui = gui
	sharedStack = stack
	return stack, gui
end

local function readSummary(): Bonuses.Summary?
	local json = player:GetAttribute("BoostsJson")
	if typeof(json) ~= "string" then
		return nil
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, json)
	return if ok then Bonuses.ReadSummary(decoded) else nil
end

function BoostsChip.Init()
	local stack, gui = BoostsChip.RightStack()

	local pillWidth = Config.Ui.BoostsPillWidthPx
	local defaultHeight = Config.Ui.CloseButtonPx

	local chip = Instance.new("TextButton")
	chip.Name = "BoostsChip"
	chip.LayoutOrder = 1
	chip.Size = UDim2.fromOffset(pillWidth, defaultHeight)
	chip.BackgroundColor3 = UiStyle.Ink
	chip.BackgroundTransparency = 0
	chip.BorderSizePixel = 0
	chip.AutoButtonColor = false
	chip.Text = ""
	chip.Visible = false
	chip.Parent = stack
	local grow = UiStyle.GrowWithHud(chip)
	local corner = UiStyle.Round(chip)
	UiStyle.Outline(chip)

	local summaryLabel = Instance.new("TextLabel")
	summaryLabel.BackgroundTransparency = 1
	summaryLabel.Position = UDim2.fromOffset(10, 2)
	summaryLabel.Size = UDim2.new(1, -20, 0, defaultHeight - 4)
	summaryLabel.Font = UiStyle.Font
	summaryLabel.TextColor3 = GOLD
	summaryLabel.TextStrokeColor3 = UiStyle.Ink
	summaryLabel.TextStrokeTransparency = 0
	summaryLabel.TextScaled = true
	summaryLabel.TextTruncate = Enum.TextTruncate.AtEnd
	summaryLabel.Parent = chip
	local summaryLimit = Instance.new("UITextSizeConstraint")
	summaryLimit.MaxTextSize = 15
	summaryLimit.MinTextSize = 11
	summaryLimit.Parent = summaryLabel

	local rows: { TextLabel } = {}
	for index = 1, MAX_ROWS do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(10, defaultHeight + (index - 1) * ROW_HEIGHT)
		row.Size = UDim2.new(1, -20, 0, ROW_HEIGHT)
		row.Font = UiStyle.Font
		row.TextColor3 = Color3.new(1, 1, 1)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextScaled = true
		row.TextTruncate = Enum.TextTruncate.AtEnd
		row.Visible = false
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 12
		limit.MinTextSize = 10
		limit.Parent = row
		row.Parent = chip
		rows[index] = row
	end

	local expanded = false
	local function refresh()
		local summary = readSummary()
		if not summary then
			chip.Visible = false
			return
		end
		local parts: { string } = {}
		if summary.growth ~= 1 then
			table.insert(parts, "Growth ×" .. Bonuses.FormatMult(summary.growth))
		end
		if summary.coins ~= 1 then
			table.insert(parts, "Coins ×" .. Bonuses.FormatMult(summary.coins))
		end
		if summary.pop ~= 1 then
			table.insert(parts, "POP ×" .. Bonuses.FormatMult(summary.pop))
		end
		chip.Visible = player:GetAttribute("TutorialDone") == true
			and not PopupQueue.IsTopPanelOpen()
			and #parts > 0
		if not chip.Visible then
			expanded = false
			return
		end

		local m = UiStyle.RightStackLayout(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		local invitePanel = stack:FindFirstChild("InviteToast")
		if
			expanded
			and m.compact
			and invitePanel
			and invitePanel:IsA("GuiObject")
			and invitePanel.Visible
		then
			expanded = false
		end

		grow.Scale = UiStyle.CurrentScale()
		local pillHeight = m.boostsHeight / grow.Scale
		summaryLabel.Size = UDim2.new(1, -16, 0, pillHeight - 4)
		summaryLabel.Text = "⚡ " .. table.concat(parts, " · ")
		local items = summary.items
		local shown = if expanded then math.min(#items, MAX_ROWS) else 0
		for index, row in rows do
			local item = items[index]
			row.Position = UDim2.fromOffset(8, pillHeight + (index - 1) * ROW_HEIGHT)
			if index == MAX_ROWS and #items > MAX_ROWS then
				row.Text = string.format("+%d more", #items - (MAX_ROWS - 1))
			else
				row.Text = if item then item.name .. "  " .. item.effect else ""
			end
			row.Visible = index <= shown
		end
		chip.Size = UDim2.fromOffset(
			math.min(pillWidth, m.width / grow.Scale),
			if shown > 0 then pillHeight + shown * ROW_HEIGHT + 6 else pillHeight
		)
		corner.CornerRadius = if shown > 0
			then UDim.new(0, Config.Ui.CardRadius)
			else UDim.new(1, 0)
	end

	chip.Activated:Connect(function()
		expanded = not expanded
		refresh()
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	stack.ChildAdded:Connect(function(child)
		if child.Name == "InviteToast" and child:IsA("GuiObject") then
			child:GetPropertyChangedSignal("Visible"):Connect(refresh)
		end
	end)
	PopupQueue.OnTopPanelChanged(function(open)
		if open then
			expanded = false
		end
		refresh()
	end)
	player:GetAttributeChangedSignal("BoostsJson"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
	refresh()
end

return BoostsChip
