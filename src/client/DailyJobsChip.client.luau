--!strict
--[[
"Jobs 1/3" chip for Today's 3 Snack Jobs. Display only: the server counts every job and pays the
coins (server/DailyJobs) and publishes progress in the DailyJobsJson player attribute.

The stack row stays one 44 px button, so opening the jobs does not grow the top banners
into the phone snack bar. The three lines sit in their own panel just above that bar.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyJobsMath = require(ReplicatedStorage.Shared.DailyJobsMath)
local PopupQueue = require(script.Parent.PopupQueue)

local player = Players.LocalPlayer
local settings = Config.DailyJobs

local CHIP_WIDTH = 260
local TOUCH_HEIGHT = 44
local LINE_HEIGHT = 22
local AFTER_OTHER_BANNERS = 100 -- LayoutOrder; the other banners use the default 0
local SIDE_PADDING = 8
local BACKGROUND = Color3.fromRGB(30, 24, 56)
local GOLD = Color3.fromRGB(255, 214, 92)
local WHITE = Color3.new(1, 1, 1)

type Today = { Jobs: { DailyJobsMath.Job }, Progress: { number } }

local jobsById: { [string]: DailyJobsMath.Job } = {}
for _, job in settings.Pool do
	jobsById[job.Id] = job
end

-- Today's jobs and progress from the attribute, or nil before the server has sent them.
local function readState(): Today?
	local json = player:GetAttribute("DailyJobsJson")
	if typeof(json) ~= "string" then
		return nil
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or typeof(decoded) ~= "table" or typeof(decoded.ids) ~= "table" then
		return nil
	end
	local jobs: { DailyJobsMath.Job } = {}
	local progress: { number } = {}
	for index, id in decoded.ids do
		local job = jobsById[id]
		local count = decoded.n and decoded.n[index]
		if not job or typeof(count) ~= "number" then
			return nil
		end
		jobs[index] = job
		progress[index] = count
	end
	return { Jobs = jobs, Progress = progress }
end

local function makeLabel(parent: Instance, height: number, maxTextSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = WHITE
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextScaled = true
	label.TextTruncate = Enum.TextTruncate.AtEnd
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxTextSize
	limit.MinTextSize = 9
	limit.Parent = label
	label.Parent = parent
	return label
end

local chip = Instance.new("Frame")
chip.Name = "DailyJobsChip"
chip.LayoutOrder = AFTER_OTHER_BANNERS
chip.Size = UDim2.fromOffset(CHIP_WIDTH, TOUCH_HEIGHT)
chip.BackgroundColor3 = BACKGROUND
chip.BackgroundTransparency = 0.1
chip.BorderSizePixel = 0
chip.Visible = false

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = chip
local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, SIDE_PADDING)
padding.PaddingRight = UDim.new(0, SIDE_PADDING)
padding.Parent = chip
local header = Instance.new("TextButton")
header.Name = "Header"
header.LayoutOrder = 0
header.Size = UDim2.new(1, 0, 0, TOUCH_HEIGHT)
header.BackgroundTransparency = 1
header.AutoButtonColor = false
header.Font = Enum.Font.GothamBold
header.TextScaled = true
header.TextColor3 = WHITE
local headerLimit = Instance.new("UITextSizeConstraint")
headerLimit.MaxTextSize = 18
headerLimit.MinTextSize = 10
headerLimit.Parent = header
header.Parent = chip

-- Above the touch snack bar (its top is 200 px from the bottom of a phone screen).
local HOTBAR_CLEAR = 208
local details = Instance.new("Frame")
details.Name = "DailyJobsLines"
details.AnchorPoint = Vector2.new(0.5, 1)
details.Position = UDim2.new(0.5, 0, 1, -HOTBAR_CLEAR)
details.Size = UDim2.fromOffset(CHIP_WIDTH, LINE_HEIGHT * settings.JobsPerDay)
details.BackgroundColor3 = BACKGROUND
details.BackgroundTransparency = 0.1
details.BorderSizePixel = 0
details.Visible = false
local detailsCorner = Instance.new("UICorner")
detailsCorner.CornerRadius = UDim.new(0, 8)
detailsCorner.Parent = details
local detailsPad = Instance.new("UIPadding")
detailsPad.PaddingLeft = UDim.new(0, SIDE_PADDING)
detailsPad.PaddingRight = UDim.new(0, SIDE_PADDING)
detailsPad.Parent = details
local detailsLayout = Instance.new("UIListLayout")
detailsLayout.SortOrder = Enum.SortOrder.LayoutOrder
detailsLayout.Parent = details

local lines: { TextLabel } = {}
for index = 1, settings.JobsPerDay do
	local line = makeLabel(details, LINE_HEIGHT, 13)
	line.LayoutOrder = index
	lines[index] = line
end

local expanded = false

local function refresh()
	local today = readState()
	local show = today ~= nil and player:GetAttribute("TutorialDone") == true
	chip.Visible = show
	details.Visible = show and expanded
	if not today then
		return
	end
	local jobs, progress = today.Jobs, today.Progress
	local done = DailyJobsMath.CountDone(jobs, progress)
	local allDone = DailyJobsMath.AllDone(jobs, progress)
	header.Text = if allDone
		then string.format("Jobs %d/%d - all done!", done, #jobs)
		elseif expanded then string.format("Today's Snack Jobs %d/%d", done, #jobs)
		else string.format("Jobs %d/%d", done, #jobs)
	header.TextColor3 = if allDone then GOLD else WHITE
	for index, line in lines do
		local job = jobs[index]
		line.Visible = job ~= nil
		if job then
			local count = progress[index] or 0
			line.Text = if count >= job.Target
				then "✅ " .. job.Text
				else string.format("%s (%d/%d)", job.Text, count, job.Target)
			line.TextColor3 = if count >= job.Target then GOLD else WHITE
		end
	end
end

header.Activated:Connect(function()
	expanded = not expanded
	refresh()
end)
player:GetAttributeChangedSignal("DailyJobsJson"):Connect(refresh)
player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
local stack = PopupQueue.TopBanners()
chip.Parent = stack
local banners = stack.Parent
if banners then
	details.Parent = banners
	stack:GetPropertyChangedSignal("Visible"):Connect(function()
		if not stack.Visible then
			details.Visible = false
		else
			refresh()
		end
	end)
end
refresh()
