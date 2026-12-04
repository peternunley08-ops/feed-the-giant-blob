--!strict

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MutationMath = require(ReplicatedStorage.Shared.MutationMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)
local player = Players.LocalPlayer
local BlobDex = {}

local palette = table.freeze({
	Color3.fromRGB(119, 235, 158),
	Color3.fromRGB(114, 183, 255),
	Color3.fromRGB(255, 153, 214),
	Color3.fromRGB(255, 214, 105),
	Color3.fromRGB(181, 149, 255),
	Color3.fromRGB(132, 240, 228),
})
local muted = Color3.fromRGB(175, 175, 199)
local ink = Color3.fromRGB(25, 22, 44)
local cellCount = #Config.BlobTiers * #Config.Mutations
local closeAction = "CloseBlobDex"

local function label(parent: Instance, value: string, height: number, size: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Size = UDim2.new(1, -6, 0, height)
	item.BackgroundColor3 = Color3.fromRGB(48, 42, 76)
	item.BorderSizePixel = 0
	item.TextColor3 = Color3.new(1, 1, 1)
	item.Font = Enum.Font.GothamBold
	item.TextSize = size
	item.TextWrapped = true
	item.Text = value
	item.ZIndex = 4
	item.LayoutOrder = #parent:GetChildren()
	UiStyle.Round(item, 8)
	item.Parent = parent
	return item
end

local function readSet(attribute: string): { [string]: boolean }
	local encoded = player:GetAttribute(attribute)
	if typeof(encoded) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, encoded)
		if ok and typeof(decoded) == "table" then
			return decoded
		end
	end
	return {}
end

local function withCommas(value: number): string
	local digits = string.format("%.0f", value)
	return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(-?),", "%1"))
end

local function rewardText(
	name: string,
	reward: string,
	claimed: boolean,
	count: number,
	goal: number
): string
	return string.format(
		"%s  /  %s  /  %s",
		name,
		reward:gsub("(%l)(%u)", "%1 %2"),
		if claimed then "Unlocked" else count .. "/" .. goal
	)
end

function BlobDex.Init()
	local panel = StoreUI.CreatePanel("Blob-dex", "blue")
	if not panel then
		return
	end
	if not UserInputService.TouchEnabled then
		panel.Size = UDim2.new(0.94, 0, 1, -102)
	end
	local limit = panel:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(440, 530)
	end

	panel.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	panel.AutomaticCanvasSize = Enum.AutomaticSize.None
	local layout = assert(panel:FindFirstChildOfClass("UIListLayout"))
	local function updateCanvas()
		panel.CanvasSize =
			UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 2 * Config.Ui.CardPadPx) -- + StoreUI card padding
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateCanvas)

	local title = (panel:FindFirstChild("Header") :: Frame):FindFirstChild("Title") :: TextLabel
	local meterTrack = Instance.new("Frame")
	meterTrack.Name = "LuckyMeterTrack"
	meterTrack.Size = UDim2.new(1, -6, 0, 28)
	meterTrack.BackgroundColor3 = Color3.fromRGB(48, 42, 76)
	meterTrack.BorderSizePixel = 0
	meterTrack.ZIndex = 4
	meterTrack.LayoutOrder = #panel:GetChildren()
	meterTrack.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(91, 70, 155)
	fill.BorderSizePixel = 0
	fill.ZIndex = 5
	fill.Parent = meterTrack
	local meter = Instance.new("TextLabel")
	meter.Name = "Label"
	meter.Size = UDim2.fromScale(1, 1)
	meter.BackgroundTransparency = 1
	meter.TextColor3 = Color3.new(1, 1, 1)
	meter.TextStrokeColor3 = ink
	meter.TextStrokeTransparency = 0.25
	meter.Font = Enum.Font.GothamBold
	meter.TextSize = 14
	meter.TextWrapped = true
	meter.Text = ""
	meter.ZIndex = 6
	meter.Parent = meterTrack

	label(panel, "Mutation Odds (Standard POP)", 24, 14)
	local entries = {}
	for index, mutation in Config.Mutations do
		entries[index] = string.format("%s %g%%", mutation.Id, mutation.Odds)
	end
	label(
		panel,
		table.concat(entries, "   ", 1, 3) .. "\n" .. table.concat(entries, "   ", 4),
		48,
		14
	)
	local cells: { { TextLabel } } = {}
	local rowRewards: { TextLabel } = {}
	local colRewards: { TextLabel } = {}
	local function gridRow(name: string, height: number): Frame
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -6, 0, height)
		row.LayoutOrder = #panel:GetChildren()
		row.Parent = panel
		local caption = label(row, name, height, 14)
		caption.Size = UDim2.new(0.2, -2, 1, 0)
		return row
	end

	local headings = gridRow("", 30)
	local function gridCell(row: Frame, index: number, value: string, size: number): TextLabel
		local cell = label(row, value, 0, size)
		local width = 0.8 / #Config.BlobTiers
		cell.Position = UDim2.fromScale(0.2 + (index - 1) * width, 0)
		cell.Size = UDim2.new(width, -2, 1, 0)
		return cell
	end
	for index, tier in Config.BlobTiers do
		local heading = gridCell(headings, index, tier, 14)
		heading.TextColor3 = palette[index]
		heading.TextStrokeColor3 = ink
		heading.TextStrokeTransparency = 0.2
		heading.TextWrapped = false
		heading.TextScaled = true
		local headingLimit = Instance.new("UITextSizeConstraint")
		headingLimit.MaxTextSize = 14
		headingLimit.MinTextSize = 12
		headingLimit.Parent = heading
	end
	for index, mutation in Config.Mutations do
		local row = gridRow(mutation.Id, 32)
		cells[index] = {}
		for tier in Config.BlobTiers do
			cells[index][tier] = gridCell(row, tier, "?", 16)
		end
	end

	label(panel, "Row Rewards  /  Hats", 27, 14)
	for index in Config.Mutations do
		rowRewards[index] = label(panel, "", 34, 14)
	end
	label(panel, "Column Rewards  /  Plot Decorations", 27, 14)
	for index in Config.BlobTiers do
		colRewards[index] = label(panel, "", 34, 14)
	end

	updateCanvas()

	local toast = label(PopupQueue.TopBanners(), "", 60, 14)
	toast.LayoutOrder = 34
	toast.Size = UDim2.new(1, 0, 0, 60)
	toast.TextStrokeColor3 = ink
	toast.TextStrokeTransparency = 0.25
	toast.ZIndex = 10
	toast.Active = false
	toast.Visible = false
	UiStyle.Outline(toast)
	local toastLimit = Instance.new("UISizeConstraint")
	toastLimit.MaxSize = Vector2.new(440, 60)
	toastLimit.Parent = toast

	local function refresh()
		local unlocked = readSet("DexCellsJson")
		local rows = readSet("DexRowsJson")
		local cols = readSet("DexColsJson")
		title.Text = string.format(
			"Blob-dex  %d/%d",
			player:GetAttribute("DexUnlockedCount") or 0,
			cellCount
		)
		local lucky = player:GetAttribute("LuckyMeter") :: number? or 0
		local guaranteed = lucky >= Config.LuckyMeterPops
		fill.Size = UDim2.fromScale(math.clamp(lucky / Config.LuckyMeterPops, 0, 1), 1)
		meter.Text = if guaranteed
			then "NEXT POP GUARANTEED!"
			else string.format("Lucky Meter: %d/%d", lucky, Config.LuckyMeterPops)

		local columnCounts = table.create(#Config.BlobTiers, 0)
		for rowIndex, mutation in Config.Mutations do
			local count = 0
			for tierIndex in Config.BlobTiers do
				local cell = cells[rowIndex][tierIndex]
				local found = unlocked[MutationMath.DexKey(tierIndex, mutation.Id)] == true
				local tierName = Config.BlobTiers[tierIndex]
				cell.Text = if found then tierName else "?"
				cell.TextColor3 = if found then ink else muted
				cell.BackgroundColor3 = if found
					then palette[tierIndex]:Lerp(palette[rowIndex], 0.24)
					else Color3.fromRGB(55, 49, 76)
				if found then
					count += 1
					columnCounts[tierIndex] += 1
				end
			end
			rowRewards[rowIndex].Text = rewardText(
				mutation.Id,
				Config.DexRowRewards[mutation.Id],
				rows[mutation.Id] == true,
				count,
				#Config.BlobTiers
			)
		end
		for index, tier in Config.BlobTiers do
			colRewards[index].Text = rewardText(
				tier,
				Config.DexColRewards[tier],
				cols[tier] == true,
				columnCounts[index],
				#Config.Mutations
			)
		end
	end

	local function readDiscoveryId(): number
		local value = player:GetAttribute("DexNewCellId")
		return if typeof(value) == "number" then value else 0
	end

	local lastDiscoveryId = readDiscoveryId()
	local function showDiscovery()
		local currentId = readDiscoveryId()
		if currentId <= lastDiscoveryId or currentId <= 0 then
			return
		end
		lastDiscoveryId = currentId
		task.defer(function()
			if not toast.Parent or readDiscoveryId() ~= currentId then
				return
			end
			local key = player:GetAttribute("DexNewCellKey") :: string? or ""
			local tier, mutation = key:match("^(%d+):(.+)$")
			local name = Config.BlobTiers[tonumber(tier) or 0]
			if not name then
				return
			end
			local coins = player:GetAttribute("DexNewCellCoins") :: number? or 0
			local reward = player:GetAttribute("DexNewCellReward") :: string? or ""
			local labelName = if mutation == "None" then "Blob" else tostring(mutation)
			toast.Text =
				string.format("NEW! %s %s (+%s Coins!)", name, labelName, withCommas(coins))
			if reward ~= "" then
				toast.Text ..= "\nUnlocked " .. reward:gsub("(%l)(%u)", "%1 %2")
			end
			toast.Visible = true
			SoundFx.Play("DexNew")
			task.delay(3.5, function()
				if toast.Parent and readDiscoveryId() == currentId then
					toast.Visible = false
				end
			end)
		end)
	end

	local connections = {}
	for _, attribute in
		{ "DexCellsJson", "DexRowsJson", "DexColsJson", "DexUnlockedCount", "LuckyMeter" }
	do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	table.insert(
		connections,
		player:GetAttributeChangedSignal("DexNewCellId"):Connect(showDiscovery)
	)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			-- Starter chain (issue #363): the server only counts this while "Open the Blob-dex" is the step.
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local claimTask = remotes and remotes:FindFirstChild(RemoteNames.ClaimTask)
			if claimTask and claimTask:IsA("RemoteEvent") then
				claimTask:FireServer("dex")
			end
			ContextActionService:BindAction(closeAction, function(_, state)
				if state == Enum.UserInputState.Begin then
					panel.Visible = false
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction(closeAction)
		end
	end)
	panel.Destroying:Connect(function()
		ContextActionService:UnbindAction(closeAction)
		for _, connection in connections do
			connection:Disconnect()
		end
		toast:Destroy()
	end)
	refresh()
end

return table.freeze(BlobDex)
