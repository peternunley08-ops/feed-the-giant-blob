--!strict
-- Worlds travel panel (issue #333): one row per Config.Worlds.List entry (new worlds show up on
-- their own). Owned worlds get Go; locked ones show the price and "Need N more". Go only asks;
-- the server (Worlds.luau) checks ownership, cooldown and state, then moves the character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

local ROW_PX = 52
local GO_PX = 76
local player = Players.LocalPlayer
local WorldTravelUI = {}

type Row = { go: TextButton, lock: TextLabel, entry: WorldMath.WorldEntry, index: number }

local function addLabel(parent: Instance, size: UDim2, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = UiStyle.Font
	label.TextSize = 16
	label.TextColor3 = UiStyle.Text
	label.TextWrapped = true
	label.TextXAlignment = align
	label.ZIndex = 4
	label.Parent = parent
	return label
end

local function addRow(panel: ScrollingFrame, index: number, entry: WorldMath.WorldEntry): Row
	local row = Instance.new("Frame")
	row.Name = entry.Id
	row.Size = UDim2.new(1, 0, 0, ROW_PX)
	row.BackgroundTransparency = 1
	row.LayoutOrder = index
	row.ZIndex = 4
	row.Parent = panel

	local name = addLabel(row, UDim2.new(1, -GO_PX - 8, 1, 0), Enum.TextXAlignment.Left)
	name.Text = `{entry.Name}\n×{Bonuses.FormatMult(entry.CoinMultiplier)} Coins`

	local go = StoreUI.AddButton(row, "Go", "green")
	go.AnchorPoint = Vector2.new(1, 0.5)
	go.Position = UDim2.fromScale(1, 0.5)
	go.Size = UDim2.fromOffset(GO_PX, 44)
	go.ZIndex = 4

	local lock = addLabel(row, UDim2.fromScale(0.5, 1), Enum.TextXAlignment.Right)
	lock.AnchorPoint = Vector2.new(1, 0)
	lock.Position = UDim2.fromScale(1, 0)
	lock.TextSize = 14
	return { go = go, lock = lock, entry = entry, index = index }
end

function WorldTravelUI.Init()
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "WorldTravelUI")
	local remote = remotes and Startup.Wait(remotes, RemoteNames.TravelWorld, "WorldTravelUI")
	local stats = Startup.Wait(player, "leaderstats", "WorldTravelUI")
	local cash = stats and Startup.Wait(stats, "Cash", "WorldTravelUI")
	if not remote or not remote:IsA("RemoteEvent") or not cash or not cash:IsA("IntValue") then
		return
	end
	local panel = StoreUI.CreatePanel("Worlds", "blue")
	if not panel then
		return
	end

	local rows: { Row } = {}
	for index = 1, WorldMath.Count() do
		local entry = WorldMath.ByIndex(index)
		if entry then
			table.insert(rows, addRow(panel, index, entry))
		end
	end

	local function refresh()
		local unlocked = WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld"))
		for _, row in rows do
			local owned = row.index <= unlocked
			row.go.Visible = owned
			row.lock.Visible = not owned
			local need = WorldMath.NeedMore(row.entry.Price, cash.Value)
			local status = if need > 0
				then `Need {MegaPopMath.Commas(need)} more`
				else "Buy at the gate"
			row.lock.Text = `🔒 🪙 {MegaPopMath.Commas(row.entry.Price)}\n{status}`
		end
	end

	-- Mirrors the server cooldown so a double tap does not burn the rate limit.
	local lastGoAt = -math.huge
	for _, row in rows do
		row.go.Activated:Connect(function()
			if os.clock() - lastGoAt < Config.Worlds.TravelCooldownSeconds then
				SoundFx.Play("NoCoins")
				return
			end
			lastGoAt = os.clock()
			remote:FireServer(row.entry.Id)
			panel.Visible = false
		end)
	end

	player:GetAttributeChangedSignal("UnlockedWorld"):Connect(refresh)
	cash.Changed:Connect(refresh)
	refresh()
end

return table.freeze(WorldTravelUI)
