--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local FrenzyBoardHUD = {}
local player = Players.LocalPlayer
local BACKGROUND = Color3.fromRGB(30, 24, 56)
local GOLD = Color3.fromRGB(255, 214, 90)
local NAME_CHARS = 9

type RowData = { u: number, n: string, f: number }
type Payload = { m: string, rows: { RowData } }

local function formatFed(amount: number): string
	local text = string.format("%.0f", amount)
	local reversed = string.reverse(text)
	local grouped = string.gsub(reversed, "(%d%d%d)", "%1,")
	return string.reverse((string.gsub(grouped, ",$", "")))
end

local function shortName(name: string): string
	if #name <= NAME_CHARS then
		return name
	end
	return string.sub(name, 1, NAME_CHARS) .. "…"
end

local function decode(raw: unknown): Payload?
	if typeof(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(data) ~= "table" then
		return nil
	end
	local mode = data.m
	if typeof(mode) ~= "string" then
		return nil
	end
	local rows: { RowData } = {}
	if typeof(data.rows) == "table" then
		for _, row in data.rows do
			if
				typeof(row) == "table"
				and typeof(row.u) == "number"
				and typeof(row.n) == "string"
				and typeof(row.f) == "number"
			then
				table.insert(rows, { u = row.u, n = row.n, f = row.f })
			end
		end
	end
	return { m = mode, rows = rows }
end

function FrenzyBoardHUD.Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FrenzyBoardHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.Name = "Board"
	-- Right edge x 268–356 (88px); below friend chip, clears Boosts column at x 264.
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -4, 0, 166)
	panel.Size = UDim2.fromOffset(88, 18 * (Config.FrenzyBoardRows + 1) + 4)
	panel.BackgroundColor3 = BACKGROUND
	panel.BackgroundTransparency = 0.1
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(88, math.huge)
	limit.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = panel

	local heading = Instance.new("TextLabel")
	heading.BackgroundTransparency = 1
	heading.Position = UDim2.fromOffset(6, 2)
	heading.Size = UDim2.new(1, -12, 0, 16)
	heading.Font = Enum.Font.GothamBold
	heading.TextColor3 = GOLD
	heading.TextScaled = true
	heading.TextXAlignment = Enum.TextXAlignment.Left
	local headingLimit = Instance.new("UITextSizeConstraint")
	headingLimit.MaxTextSize = 11
	headingLimit.MinTextSize = 9
	headingLimit.Parent = heading
	heading.Parent = panel

	local rows: { TextLabel } = {}
	for index = 1, Config.FrenzyBoardRows do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(6, 2 + 18 * index)
		row.Size = UDim2.new(1, -12, 0, 16)
		row.Font = Enum.Font.GothamBold
		row.TextColor3 = Color3.new(1, 1, 1)
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextTruncate = Enum.TextTruncate.AtEnd
		local rowLimit = Instance.new("UITextSizeConstraint")
		rowLimit.MaxTextSize = 10
		rowLimit.MinTextSize = 8
		rowLimit.Parent = row
		row.Parent = panel
		rows[index] = row
	end

	local function refresh()
		local payload = decode(player:GetAttribute("FrenzyBoardJson"))
		if not payload or #payload.rows == 0 then
			panel.Visible = false
			return
		end
		panel.Visible = true
		if payload.m == "winner" then
			local winner = payload.rows[1]
			heading.Text = "Winner"
			for index, row in rows do
				if index == 1 and winner then
					row.Text = string.format("#1 %s %s", shortName(winner.n), formatFed(winner.f))
					row.TextColor3 = GOLD
				else
					row.Text = ""
				end
			end
			return
		end
		heading.Text = "Feeders"
		for index, rowLabel in rows do
			local entry = payload.rows[index]
			if entry then
				rowLabel.Text =
					string.format("#%d %s %s", index, shortName(entry.n), formatFed(entry.f))
				rowLabel.TextColor3 = if entry.u == player.UserId then GOLD else Color3.new(1, 1, 1)
			else
				rowLabel.Text = ""
			end
		end
	end

	player:GetAttributeChangedSignal("FrenzyBoardJson"):Connect(refresh)
	refresh()
end

return table.freeze(FrenzyBoardHUD)
