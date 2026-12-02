--!strict
--[[
Compact "Boosts" pill (issue #72, decluttered in #264): shows active total multipliers as one
small top-right pill (e.g. "⚡ Growth ×2 · Coins ×1.5"), hidden when all multipliers are 1 or a
menu panel is open. Tapping the pill toggles the source breakdown underneath it.
Also hosts the shared top-right stack (`RightStack`) so the friend chip and Invite toast stack
cleanly under it without ever overlapping each other or the centered Coin + POP bar.
Display only: the server owns every reward and publishes BoostsJson.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local PopupQueue = require(script.Parent.PopupQueue)

local player = Players.LocalPlayer
local BoostsChip = {}

local STACK_WIDTH = 196
local PILL_WIDTH = 188
local PILL_HEIGHT = 28
local ROW_HEIGHT = 16
local MAX_ROWS = 4
-- Centered 400 px Coin + POP bar ends at W/2 + 200; a 196 px stack at (1, -10) clears it at W >= 820.
local WIDE_BREAKPOINT_PX = 820
local SHORT_VIEWPORT_PX = 380
local BACKGROUND = Color3.fromRGB(30, 24, 56)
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
	stack.AnchorPoint = Vector2.new(1, 0)
	stack.Size = UDim2.fromOffset(STACK_WIDTH, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = stack

	local function placeStack()
		local top = if gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.X < WIDE_BREAKPOINT_PX
			then 50
			else 8
		stack.Position = UDim2.new(1, -10, 0, top)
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

	local chip = Instance.new("TextButton")
	chip.Name = "BoostsChip"
	chip.LayoutOrder = 1
	chip.Size = UDim2.fromOffset(PILL_WIDTH, PILL_HEIGHT)
	chip.BackgroundColor3 = BACKGROUND
	chip.BackgroundTransparency = 0.1
	chip.BorderSizePixel = 0
	chip.AutoButtonColor = false
	chip.Text = ""
	chip.Visible = false
	chip.Parent = stack
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = chip

	local summaryLabel = Instance.new("TextLabel")
	summaryLabel.BackgroundTransparency = 1
	summaryLabel.Position = UDim2.fromOffset(8, 2)
	summaryLabel.Size = UDim2.new(1, -16, 0, PILL_HEIGHT - 4)
	summaryLabel.Font = Enum.Font.GothamBold
	summaryLabel.TextColor3 = GOLD
	summaryLabel.TextScaled = true
	summaryLabel.TextTruncate = Enum.TextTruncate.AtEnd
	summaryLabel.Parent = chip
	local summaryLimit = Instance.new("UITextSizeConstraint")
	summaryLimit.MaxTextSize = 13
	summaryLimit.MinTextSize = 10
	summaryLimit.Parent = summaryLabel

	local rows: { TextLabel } = {}
	for index = 1, MAX_ROWS do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(8, PILL_HEIGHT + (index - 1) * ROW_HEIGHT)
		row.Size = UDim2.new(1, -16, 0, ROW_HEIGHT)
		row.Font = Enum.Font.GothamBold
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

		local invitePanel = stack:FindFirstChild("InviteToast")
		if
			expanded
			and gui.AbsoluteSize.Y > 0
			and gui.AbsoluteSize.Y < SHORT_VIEWPORT_PX
			and invitePanel
			and invitePanel:IsA("GuiObject")
			and invitePanel.Visible
		then
			expanded = false
		end

		summaryLabel.Text = "⚡ " .. table.concat(parts, " · ")
		local items = summary.items
		local shown = if expanded then math.min(#items, MAX_ROWS) else 0
		for index, row in rows do
			local item = items[index]
			if index == MAX_ROWS and #items > MAX_ROWS then
				row.Text = string.format("+%d more", #items - (MAX_ROWS - 1))
			else
				row.Text = if item then item.name .. "  " .. item.effect else ""
			end
			row.Visible = index <= shown
		end
		chip.Size = UDim2.fromOffset(
			PILL_WIDTH,
			if shown > 0 then PILL_HEIGHT + shown * ROW_HEIGHT + 6 else PILL_HEIGHT
		)
	end

	chip.Activated:Connect(function()
		expanded = not expanded
		refresh()
	end)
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
