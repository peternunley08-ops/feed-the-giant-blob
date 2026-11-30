--!strict
-- The plaza update sign. The server publishes NextUpdateAt and FeastEndsAt; this script only
-- turns them into text each frame, so the countdown matches real time to the second.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Schedule = require(ReplicatedStorage.Shared.Schedule)

local WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local PIXELS_PER_STUD = 50
local COMING_SOON = "Update coming soon!"

local player = Players.LocalPlayer
local gui = Instance.new("SurfaceGui")
gui.Name = "UpdateSign"
gui.Face = Enum.NormalId.Front
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = PIXELS_PER_STUD
gui.LightInfluence = 0
gui.ResetOnSpawn = false

local function addLabel(name: string, y: number, height: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.92, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
	return label
end

local function clockText(weekly: Schedule.Weekly): string
	local hour12 = (weekly.Hour - 1) % 12 + 1
	local suffix = if weekly.Hour < 12 then "AM" else "PM"
	return ("%s %d:%02d %s PT"):format(WEEKDAYS[weekly.Weekday], hour12, weekly.Minute, suffix)
end

local white = Color3.new(1, 1, 1)
addLabel("Title", 0.06, 0.22, white).Text = "New update every "
	.. clockText(Config.LiveOps.UpdateTime)
local countdown = addLabel("Countdown", 0.32, 0.36, Color3.fromRGB(255, 244, 150))
local footer = addLabel("Footer", 0.74, 0.2, white)
local feastSchedule = "Giant Feast every " .. clockText(Config.LiveOps.FeastStart)
local feastNow = ("GIANT FEAST NOW! Blobs grow %dx!"):format(Config.LiveOps.FeastMassMultiplier)

local function findBoard(): BasePart?
	local map = workspace:FindFirstChild("Map")
	local sign = map and map:FindFirstChild("UpdateSign")
	local board = sign and sign:FindFirstChild("Board")
	return if board and board:IsA("BasePart") then board else nil
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local lastWhole: number? = nil
local lastFeasting: boolean? = nil
local function render()
	-- The board can stream in and out, so look it up again whenever it is missing.
	local adornee = gui.Adornee
	if not adornee or not adornee:IsDescendantOf(workspace) then
		gui.Adornee = findBoard()
	end

	local now = workspace:GetServerTimeNow()
	local nextAt = ReplicatedStorage:GetAttribute("NextUpdateAt")
	local rawLeft = if typeof(nextAt) == "number" then nextAt - now else 0
	local whole = if rawLeft == rawLeft
			and rawLeft > 0
			and rawLeft < math.huge
		then math.ceil(rawLeft)
		else 0
	if whole ~= lastWhole then
		lastWhole = whole
		local left = if whole > 0 then Schedule.FormatCountdown(whole) else nil
		setText(countdown, if left then "Next update in " .. left else COMING_SOON)
	end

	local feastEnds = ReplicatedStorage:GetAttribute("FeastEndsAt")
	local feasting = typeof(feastEnds) == "number" and feastEnds > now
	if feasting ~= lastFeasting then
		lastFeasting = feasting
		setText(footer, if feasting then feastNow else feastSchedule)
	end
end

gui.Parent = player:WaitForChild("PlayerGui")
render()
task.spawn(function()
	while gui.Parent do
		render()
		task.wait(Config.LiveOps.PollSeconds)
	end
end)
