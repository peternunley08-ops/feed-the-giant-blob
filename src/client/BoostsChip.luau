--!strict
--[[
The "Boosts" chip (issue #72): lists your active boosts and the totals, for example
"Growth ×4 · Coins ×2". Display only. The server decides every reward and publishes the
summary in the BoostsJson player attribute (server/BonusSources), including live feeding
bonuses (Yum Combo, Feeding Frenzy, Best Buddies) on your blob.

Placement: the left column under the Pops leaderboard and the Snack Storm timer
(x = 8, y = 140). At 360 px wide it spans x 8-158, clear of the Daily button (x 176+), the
top-center row at y = 86 and the left-side buttons (which start at half the screen height
minus 58). It hides during the tutorial, whose hint sits at y = 137-171 across the screen.
DisplayOrder 0 keeps opened panels and toasts on top of it.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)

local player = Players.LocalPlayer
local BoostsChip = {}

local TOP = 48 + 18 * (Config.LeaderboardHudRows + 1) + 20
local WIDTH = 150
local HEADER_HEIGHT = 18
local TOTAL_LINE_HEIGHT = 14
local SUBTITLE_HEIGHT = 11
local ROW_HEIGHT = 14
local MAX_ROWS = 4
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
	bold: boolean?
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
	limit.MaxTextSize = size
	limit.MinTextSize = 8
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
	chip.Position = UDim2.fromOffset(8, TOP)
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

	local totalGrowth = makeLabel(chip, 0, TOTAL_LINE_HEIGHT, 11, false)
	totalGrowth.TextColor3 = GOLD
	local growthNote = makeLabel(chip, 0, SUBTITLE_HEIGHT, 9, false, false)
	growthNote.TextColor3 = Color3.fromRGB(210, 210, 220)
	growthNote.Text = "manual throws, active now"
	local totalCoins = makeLabel(chip, 0, TOTAL_LINE_HEIGHT, 11, false)
	totalCoins.TextColor3 = GOLD
	local totalPop = makeLabel(chip, 0, TOTAL_LINE_HEIGHT, 11, false)
	totalPop.TextColor3 = GOLD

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
			and (showGrowth or showCoins or showPop)
		if not chip.Visible then
			return
		end

		local y = HEADER_HEIGHT
		totalGrowth.Visible = showGrowth
		if showGrowth then
			totalGrowth.Text = "Throw growth ×" .. Bonuses.FormatMult(summary.growth)
			totalGrowth.Position = UDim2.fromOffset(6, y)
			y += TOTAL_LINE_HEIGHT
			growthNote.Visible = true
			growthNote.Position = UDim2.fromOffset(6, y)
			y += SUBTITLE_HEIGHT + 2
		else
			growthNote.Visible = false
		end

		totalCoins.Visible = showCoins
		if showCoins then
			totalCoins.Text = "Coins ×" .. Bonuses.FormatMult(summary.coins)
			totalCoins.Position = UDim2.fromOffset(6, y)
			y += TOTAL_LINE_HEIGHT
		end

		totalPop.Visible = showPop
		if showPop then
			totalPop.Text = "POP ×" .. Bonuses.FormatMult(summary.pop)
			totalPop.Position = UDim2.fromOffset(6, y)
			y += TOTAL_LINE_HEIGHT
		end

		local rowTop = y
		local items = summary.items
		local shown = math.min(#items, MAX_ROWS)
		for index, row in rows do
			local item = items[index]
			if index == MAX_ROWS and #items > MAX_ROWS then
				row.Text = string.format("+%d more", #items - MAX_ROWS + 1)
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
