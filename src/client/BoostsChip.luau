--!strict
--[[
The "Boosts" chip (issue #72): lists your active boosts and the totals, for example
"Growth ×4 · Coins ×2". Display only. The server decides every reward and publishes the
summary in the BoostsJson player attribute (server/BonusSources), including live feeding
bonuses (Yum Combo, Feeding Frenzy, Best Buddies) on your blob.

Placement: x = 96 (4 px past the 84 px Wardrobe column at x = 8), y = 164 (6 px under the Pops board), width 168.
At 844×390 the chip spans x 96–264 and y up to ~267, clear of Wardrobe (x 8–92, y 137–171)
and the friend bonus chip (x 646–746, y 124–162). At 1280×720 and 1920×1080 Wardrobe sits
at mid-left (y ≈ 302–336 and 482–516), and the chip is right of x 92 anyway. Top-center Daily
lives in the y ≈ 6 bar. DisplayOrder 0 keeps opened panels and toasts on top of it.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)

local player = Players.LocalPlayer
local BoostsChip = {}

local LEFT = 96
local TOP = 86 + 18 * (Config.LeaderboardHudRows + 1) + 6 -- just below the Pops board (HudController: y 86, 18 px rows)
local WIDTH = 168
local HEADER_HEIGHT = 18
local TOTALS_LINE_HEIGHT = 14
local SUBTITLE_HEIGHT = 13
local ROW_HEIGHT = 14
local MAX_ROWS = 4
local PINNED_ROW = "Lit Tree"
local BACKGROUND = Color3.fromRGB(30, 24, 56)
local GOLD = Color3.fromRGB(255, 214, 92)

local MANUAL_THROW = {
	["Yum Combo"] = "manual throw",
	["Feeding Frenzy"] = "manual throw",
}

local function chipRowName(name: string): string
	local tag = MANUAL_THROW[name]
	return if tag then name .. " (" .. tag .. ")" else name
end

local function makeLabel(
	parent: Instance,
	y: number,
	height: number,
	size: number,
	truncateEnd: boolean?,
	bold: boolean?,
	minSize: number?
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(6, y)
	label.Size = UDim2.new(1, -12, 0, height)
	label.Font = if bold == false then Enum.Font.Gotham else Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextScaled = true
	label.TextTruncate = if truncateEnd == false
		then Enum.TextTruncate.None
		else Enum.TextTruncate.AtEnd
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = math.max(size, minSize or 12)
	limit.MinTextSize = minSize or 12
	limit.Parent = label
	label.Parent = parent
	return label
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
	local gui = Instance.new("ScreenGui")
	gui.Name = "BoostsHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 0
	gui.Parent = player:WaitForChild("PlayerGui")

	local chip = Instance.new("Frame")
	chip.Name = "BoostsChip"
	chip.Position = UDim2.fromOffset(LEFT, TOP)
	chip.Size = UDim2.fromOffset(WIDTH, HEADER_HEIGHT)
	chip.BackgroundColor3 = BACKGROUND
	chip.BackgroundTransparency = 0.1
	chip.BorderSizePixel = 0
	chip.Visible = false
	chip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = chip

	local header = makeLabel(chip, 2, HEADER_HEIGHT - 4, 12, false)
	header.Text = "Boosts"
	header.TextColor3 = GOLD

	local totalsLine = makeLabel(chip, 0, TOTALS_LINE_HEIGHT, 10, false, true, 8)
	totalsLine.TextColor3 = GOLD
	local growthNote = makeLabel(chip, 0, SUBTITLE_HEIGHT, 9, false, false)
	growthNote.TextColor3 = Color3.fromRGB(210, 210, 220)
	local growthStroke = Instance.new("UIStroke")
	growthStroke.Color = BACKGROUND
	growthStroke.Thickness = 1
	growthStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	growthStroke.Parent = growthNote
	growthNote.Text = "manual throws, active now"

	local rows: { TextLabel } = {}
	for index = 1, MAX_ROWS do
		rows[index] = makeLabel(chip, HEADER_HEIGHT + (index - 1) * ROW_HEIGHT, ROW_HEIGHT, 11)
	end

	local function refresh()
		local summary = readSummary()
		if not summary then
			chip.Visible = false
			return
		end
		local showGrowth = summary.growth ~= 1
		local showCoins = summary.coins ~= 1
		local showPop = summary.pop ~= 1
		chip.Visible = player:GetAttribute("TutorialDone") == true
			and (showGrowth or showCoins or showPop or #summary.items > 0)
		if not chip.Visible then
			return
		end

		local parts: { string } = {}
		if showGrowth then
			table.insert(parts, "Growth ×" .. Bonuses.FormatMult(summary.growth))
		end
		if showCoins then
			table.insert(parts, "Coins ×" .. Bonuses.FormatMult(summary.coins))
		end
		if showPop then
			table.insert(parts, "POP ×" .. Bonuses.FormatMult(summary.pop))
		end
		totalsLine.Text = table.concat(parts, "  ")
		totalsLine.Visible = #parts > 0

		local y = HEADER_HEIGHT
		totalsLine.Position = UDim2.fromOffset(6, y)
		if totalsLine.Visible then
			y += TOTALS_LINE_HEIGHT
		end

		if showGrowth then
			growthNote.Visible = true
			growthNote.Position = UDim2.fromOffset(6, y)
			y += SUBTITLE_HEIGHT + 2
		else
			growthNote.Visible = false
		end

		local rowTop = y
		local items = summary.items
		local pinned: Bonuses.SummaryItem? = nil
		local others: { Bonuses.SummaryItem } = {}
		for _, item in items do
			if item.name == PINNED_ROW then
				pinned = item
			else
				table.insert(others, item)
			end
		end
		local display: { Bonuses.SummaryItem? } = {}
		local displayCount = #items
		if #items <= MAX_ROWS then
			display = items
		elseif pinned then
			local slots = MAX_ROWS - 2
			displayCount = math.min(slots, #others) + 1
			for index = 1, math.min(slots, #others) do
				display[index] = others[index]
			end
			display[MAX_ROWS - 1] = pinned
		else
			displayCount = MAX_ROWS - 1
			for index = 1, MAX_ROWS - 1 do
				display[index] = items[index]
			end
		end
		local overflow = #items - displayCount
		local shown = if overflow > 0 then MAX_ROWS else displayCount
		for index, row in rows do
			local item = display[index]
			if index == MAX_ROWS and overflow > 0 then
				row.Text = string.format("+%d more", overflow)
				row.Visible = true
			else
				row.Text = if item then chipRowName(item.name) .. "  " .. item.effect else ""
			end
			row.Position = UDim2.fromOffset(6, rowTop + (index - 1) * ROW_HEIGHT)
			row.Visible = index <= shown
		end
		chip.Size = UDim2.fromOffset(WIDTH, rowTop + shown * ROW_HEIGHT + 2)
	end

	player:GetAttributeChangedSignal("BoostsJson"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
	refresh()
end

return BoostsChip
