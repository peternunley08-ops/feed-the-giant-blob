--!strict
--[[
The "Gloop squad" chip (post-launch idea #23): while the Great Gloop is awake, lists your
friends who are feeding it with you and each one's share of the goal, plus you. Hidden when
no friend is feeding. Display only: it reads the server's GloopTopJson and your own
GloopFill, and fires no remotes.

Placement: a row in the PopupQueue.TopBanners stack (LayoutOrder 27, right under the
"Top Gloop feeders" board), so it starts at y 86 below the top button row (y 48-80), and
never touches the BoostsHUD, the Daily button, or a Frenzy banner (those stack in the same
column). 190 px wide, so it fits a 360 px screen.

Friends: Player:IsFriendsWith, asked once per user for the whole session (like
server/Friends.luau) and never again.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GloopSquad = require(ReplicatedStorage.Shared.GloopSquad)
local PopupQueue = require(script.Parent.PopupQueue)

local GloopSquadChip = {}

local settings = Config.GreatGloop
local DARK = Color3.fromRGB(40, 24, 70)
local GOLD = Color3.fromRGB(255, 211, 65)
local WIDTH = 190
local ROW_HEIGHT = 20
local PADDING = 6

local player = Players.LocalPlayer
local friendCache: { [number]: boolean } = {}
local asked: { [number]: boolean } = {}

local function number(source: Instance, name: string): number
	local value = source:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

local function isFriend(userId: number): boolean
	if RunService:IsStudio() and Config.TestFriends then
		return true
	end
	return friendCache[userId] == true
end

-- shortcut: a failed lookup counts as "not a friend" for the session, like server/Friends.
local function lookUp(userId: number, onFriend: () -> ())
	if asked[userId] or userId == player.UserId then
		return
	end
	asked[userId] = true
	task.spawn(function()
		local ok, result = pcall(function()
			return player:IsFriendsWith(userId)
		end)
		if ok and result == true then
			friendCache[userId] = true
			onFriend()
		end
	end)
end

local function makeLabel(parent: Instance, y: number, align: Enum.TextXAlignment): TextLabel
	local result = Instance.new("TextLabel")
	result.BackgroundTransparency = 1
	result.Position = UDim2.fromOffset(PADDING, y)
	result.Size = UDim2.new(1, -2 * PADDING, 0, ROW_HEIGHT - 2)
	result.Font = Enum.Font.FredokaOne
	result.TextScaled = true
	result.TextColor3 = Color3.new(1, 1, 1)
	result.TextXAlignment = align
	result.TextTruncate = Enum.TextTruncate.AtEnd
	result.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Color = DARK
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = result
	result.Parent = parent
	return result
end

function GloopSquadChip.Init()
	local chip = Instance.new("Frame")
	chip.Name = "GloopSquad"
	chip.LayoutOrder = 27
	chip.BackgroundColor3 = DARK
	chip.BackgroundTransparency = 0.2
	chip.Visible = false
	chip.Parent = PopupQueue.TopBanners()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = chip

	local heading = makeLabel(chip, 3, Enum.TextXAlignment.Left)
	heading.Text = "Gloop squad"
	heading.TextColor3 = GOLD
	local rows: { TextLabel } = {}
	for index = 1, settings.SquadMaxFriends + 1 do
		table.insert(rows, makeLabel(chip, 3 + ROW_HEIGHT * index, Enum.TextXAlignment.Left))
	end

	local function refresh()
		local awake = ReplicatedStorage:GetAttribute("GloopState") == "Awake"
			and player:GetAttribute("TutorialDone") == true
		local top = GloopSquad.ParseTop(ReplicatedStorage:GetAttribute("GloopTopJson"))
		for _, row in top do
			lookUp(row.u, refresh)
		end
		local squad = if awake
			then GloopSquad.Build(
				top,
				isFriend,
				player.UserId,
				number(player, "GloopFill"),
				number(ReplicatedStorage, "GloopGoal"),
				settings.SquadMaxFriends
			)
			else {}
		chip.Visible = #squad > 0
		chip.Size = UDim2.fromOffset(WIDTH, ROW_HEIGHT * (#squad + 1) + 2 * PADDING)
		for index, row in rows do
			local entry = squad[index]
			row.Text = if entry then ("%s  %d%%"):format(entry.name, entry.percent) else ""
			row.TextColor3 = if entry and entry.isYou then GOLD else Color3.new(1, 1, 1)
		end
	end

	ReplicatedStorage:GetAttributeChangedSignal("GloopState"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("GloopTopJson"):Connect(refresh)
	ReplicatedStorage:GetAttributeChangedSignal("GloopGoal"):Connect(refresh)
	player:GetAttributeChangedSignal("GloopFill"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
	refresh()
end

return GloopSquadChip
