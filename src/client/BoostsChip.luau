--!strict
--[[
The "Boosts" chip (issue #72): lists your active boosts and the totals, for example
"Growth ×4 · Coins ×2". Display only. The server decides every reward and publishes the
summary in the BoostsJson player attribute (server/BonusSources).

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
local ROW_HEIGHT = 14
local MAX_ROWS = 4
local PINNED_ROW = "Lit Tree"
local BACKGROUND = Color3.fromRGB(30, 24, 56)
local GOLD = Color3.fromRGB(255, 214, 92)

local function makeLabel(parent: Instance, y: number, height: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(6, y)
	label.Size = UDim2.new(1, -12, 0, height)
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextScaled = true
	label.TextTruncate = Enum.TextTruncate.AtEnd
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

	local totals = makeLabel(chip, 2, HEADER_HEIGHT - 4, 12)
	totals.TextColor3 = GOLD
	local rows: { TextLabel } = {}
	for index = 1, MAX_ROWS do
		rows[index] = makeLabel(chip, HEADER_HEIGHT + (index - 1) * ROW_HEIGHT, ROW_HEIGHT, 11)
	end

	local function refresh()
		local summary = readSummary()
		local label = if summary then Bonuses.Label(summary) else ""
		chip.Visible = player:GetAttribute("TutorialDone") == true and label ~= ""
		if not summary or not chip.Visible then
			return
		end
		totals.Text = "Boosts  " .. label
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
				row.Text = if item then item.name .. "  " .. item.effect else ""
				row.Visible = index <= shown and item ~= nil
			end
		end
		chip.Size = UDim2.fromOffset(WIDTH, HEADER_HEIGHT + shown * ROW_HEIGHT + 2)
	end

	player:GetAttributeChangedSignal("BoostsJson"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
	refresh()
end

return BoostsChip
