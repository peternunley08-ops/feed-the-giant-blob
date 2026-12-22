--!strict
-- Client coin gates + tiny "Next world" progress pill (issue #301).
-- Display and buy requests only: the server validates price, order, reach and saves unlocks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

local GOLD = Color3.fromRGB(255, 212, 72)
local BARRIER = Color3.fromRGB(110, 220, 255)
local ARCH_PARTS = {
	{ size = Vector3.new(1.4, 9, 1.4), offset = Vector3.new(-5.5, 4.5, 0) },
	{ size = Vector3.new(1.4, 9, 1.4), offset = Vector3.new(5.5, 4.5, 0) },
	{ size = Vector3.new(12.6, 1.2, 1.6), offset = Vector3.new(0, 9.2, 0) },
}

type GateView = {
	index: number,
	entry: WorldMath.WorldEntry,
	barrier: Part,
	billboard: BillboardGui,
	button: TextButton,
	prompt: ProximityPrompt,
}

local player = Players.LocalPlayer
local WorldGates = {}

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, mat
	p.Parent = parent
	return p
end

local function label(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	maxSize: number
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Position, l.Size = 1, pos, size
	l.Font, l.TextColor3, l.TextScaled = UiStyle.Font, color, true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize, c.MinTextSize, c.Parent = maxSize, 10, l
	l.Parent = parent
	return l
end

local function buildGate(
	folder: Folder,
	playerGui: PlayerGui,
	index: number,
	entry: WorldMath.WorldEntry,
	cf: CFrame,
	onTryBuy: (number, WorldMath.WorldEntry) -> ()
): GateView
	for _, spec in ARCH_PARTS do
		part(folder, spec.size, cf * CFrame.new(spec.offset), GOLD, Enum.Material.SmoothPlastic)
	end
	local barrier = part(
		folder,
		Vector3.new(9.6, 8.4, 0.6),
		cf * CFrame.new(0, 4.4, 0),
		BARRIER,
		Enum.Material.Neon
	)
	barrier.Name, barrier.Transparency, barrier.CastShadow = "Gate_" .. entry.Id, 0.55, false

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.ActionText = entry.Name, "Buy"
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 16, false
	prompt.Parent = barrier

	local billboard = Instance.new("BillboardGui")
	billboard.Name, billboard.Adornee = "WorldGate_" .. entry.Id, barrier
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	billboard.Size, billboard.MaxDistance = UDim2.fromOffset(220, 128), 42
	billboard.Active, billboard.ResetOnSpawn, billboard.Parent = true, false, playerGui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	UiStyle.Card(card)
	card.Parent = billboard

	label(card, UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, 28), UiStyle.Text, 22).Text =
		entry.Name
	local mult = Bonuses.FormatMult(entry.CoinMultiplier)
	local priceText = `🪙 {MegaPopMath.Commas(entry.Price)}  ·  ×{mult} Coins`
	label(card, UDim2.fromOffset(8, 36), UDim2.new(1, -16, 0, 24), UiStyle.Text, 16).Text =
		priceText

	local button = Instance.new("TextButton")
	button.Position, button.Size, button.Text =
		UDim2.new(0, 8, 1, -52), UDim2.new(1, -16, 0, 44), "Buy"
	UiStyle.Candy(button, "green")
	button.Parent = card

	local function clicked()
		onTryBuy(index, entry)
	end
	button.Activated:Connect(clicked)
	prompt.Triggered:Connect(clicked)
	return {
		index = index,
		entry = entry,
		barrier = barrier,
		billboard = billboard,
		button = button,
		prompt = prompt,
	}
end

local function makeHint(hud: ScreenGui): (Frame, Frame, UIGradient, TextLabel)
	local hint = Instance.new("Frame")
	hint.Name = "NextWorldHint"
	hint.BackgroundColor3, hint.BackgroundTransparency = UiStyle.Ink, 0
	hint.BorderSizePixel, hint.ClipsDescendants, hint.Visible = 0, true, false
	UiStyle.Round(hint)
	UiStyle.Outline(hint)
	hint.Parent = hud
	UiStyle.BindRightHud(hud, hint, "nextWorld")

	local fill = Instance.new("Frame")
	fill.Size, fill.BorderSizePixel = UDim2.fromScale(0, 1), 0
	fill.BackgroundColor3, fill.BackgroundTransparency, fill.Parent = Color3.new(1, 1, 1), 0, hint
	UiStyle.Round(fill)
	local fillGrad = UiStyle.Gradient(fill, "blue")

	local text =
		label(hint, UDim2.fromOffset(10, 2), UDim2.new(1, -20, 1, -4), Color3.new(1, 1, 1), 13)
	text.Name = "WorldProgress"
	text.TextStrokeColor3 = UiStyle.Ink
	text.TextStrokeTransparency = 0
	text.ZIndex = 2
	return hint, fill, fillGrad, text
end

function WorldGates.Init()
	local playerGui = Startup.Wait(player, "PlayerGui", "WorldGates")
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "WorldGates")
	local buyRemote = remotes and Startup.Wait(remotes, RemoteNames.BuyWorld, "WorldGates")
	local stats = Startup.Wait(player, "leaderstats", "WorldGates")
	local cashValue = stats and Startup.Wait(stats, "Cash", "WorldGates")
	if
		not (
			playerGui
			and playerGui:IsA("PlayerGui")
			and buyRemote
			and buyRemote:IsA("RemoteEvent")
			and cashValue
			and cashValue:IsA("IntValue")
		)
	then
		return
	end

	local hud = Startup.Wait(playerGui, "BlobHUD", "WorldGates")
	if not hud or not hud:IsA("ScreenGui") then
		return
	end
	local hint, fill, fillGrad, hintText = makeHint(hud)
	local surfaces: { Instance } = { workspace.Terrain }
	local map = workspace:WaitForChild("Map", 10)
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(surfaces, ground)
	end

	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "WorldGates", workspace

	local lastBuyAt = -math.huge
	local function onTryBuy(index: number, entry: WorldMath.WorldEntry)
		if os.clock() - lastBuyAt < 0.5 then
			return
		end
		local unlocked = WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld"))
		if index == unlocked + 1 and WorldMath.CanUnlock(unlocked, entry.Id, cashValue.Value) then
			lastBuyAt = os.clock()
			SoundFx.Play("Click")
			buyRemote:FireServer(entry.Id)
		else
			SoundFx.Play("NoCoins")
		end
	end

	local gates: { GateView } = {}
	for index = 2, WorldMath.Count() do
		local entry = WorldMath.ByIndex(index)
		local base = entry and WorldMath.GateCFrame(entry.Id)
		if entry and base then
			local lift = GroundSnap.fit(GroundSnap.sample({ base.Position }, surfaces))
			local cf = base + Vector3.new(0, lift, 0)
			table.insert(gates, buildGate(folder, playerGui, index, entry, cf, onTryBuy))
		end
	end

	local lastUnlocked: number? = nil
	local function refresh()
		local rawUnlocked = player:GetAttribute("UnlockedWorld")
		local unlocked = WorldMath.SanitizeUnlocked(rawUnlocked)
		if lastUnlocked and unlocked > lastUnlocked then
			SoundFx.Play("TierFanfare")
		end
		if typeof(rawUnlocked) == "number" then
			lastUnlocked = unlocked
		end

		local cash = cashValue.Value
		for _, gate in gates do
			local opened = gate.index <= unlocked
			gate.barrier.CanCollide, gate.barrier.CanQuery = not opened, not opened
			gate.barrier.Transparency, gate.billboard.Enabled =
				if opened then 1 else 0.55, not opened
			if opened then
				gate.prompt.Enabled = false
			elseif gate.index == unlocked + 1 then
				local afford = cash >= gate.entry.Price
				local need = MegaPopMath.Commas(WorldMath.NeedMore(gate.entry.Price, cash))
				gate.prompt.Enabled = afford
				gate.prompt.ActionText = `Buy ({MegaPopMath.Commas(gate.entry.Price)})`
				gate.button.Text = if afford then "Buy" else `Need {need} more`
				UiStyle.SetKind(gate.button, if afford then "green" else "grey")
			else
				local prev = WorldMath.ByIndex(gate.index - 1)
				gate.prompt.Enabled = false
				gate.button.Text = `Unlock {if prev then prev.Name else "previous"} first`
				UiStyle.SetKind(gate.button, "grey")
			end
		end

		local _, nextWorld = WorldMath.NextWorld(unlocked)
		hint.Visible = player:GetAttribute("TutorialDone") == true
			and nextWorld ~= nil
			and not PopupQueue.IsTopPanelOpen()
		if nextWorld then
			local price = nextWorld.Price
			local ready = cash >= price
			fill.Size = UDim2.fromScale(math.clamp(cash / math.max(price, 1), 0, 1), 1)
			fill.Visible = cash > 0
			UiStyle.SetGradient(fillGrad, if ready then "popFill" else "blue")
			local target = MegaPopMath.Commas(price)
			local progress = if ready
				then `Ready • {target} coins`
				else `{MegaPopMath.Commas(cash)} / {target}`
			hintText.Text = nextWorld.Name .. "\n" .. progress
		end
	end

	PopupQueue.OnTopPanelChanged(refresh)
	cashValue.Changed:Connect(refresh)
	player:GetAttributeChangedSignal("UnlockedWorld"):Connect(refresh)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(refresh)
	refresh()
end

return WorldGates
