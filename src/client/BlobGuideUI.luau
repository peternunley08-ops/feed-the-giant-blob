--!strict
-- Blob Guide map & wayfinder panel (issue #297): read-only client UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BlobGuideMath = require(ReplicatedStorage.Shared.BlobGuideMath)
local Config = require(ReplicatedStorage.Shared.Config)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PlotSigns = require(script.Parent.PlotSigns)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

local GUIDE = Config.BlobGuide
local CHRISTMAS = Config.Season.Christmas == true
local CARD_BG = Color3.fromHex("FFFDF7")
local STATUS_STYLE: { [BlobGuideMath.WorldStatus]: { kind: string, label: string, color: Color3 } } =
	{
		unlocked = { kind = "green", label = "Open", color = Color3.fromHex("20B45D") },
		ready = { kind = "gold", label = "Ready!", color = Color3.fromHex("FFB724") },
		saving = { kind = "blue", label = "Next", color = Color3.fromHex("278BE6") },
		locked = { kind = "grey", label = "Locked", color = Color3.fromHex("A79FB8") },
	}

local player = Players.LocalPlayer
local BlobGuideUI = {}

local function makeText(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	maxPx: number,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Position, l.Size, l.ZIndex = 1, pos, size, 5
	l.Font, l.TextColor3, l.Text = UiStyle.Font, UiStyle.Ink, text
	l.TextScaled, l.TextWrapped = true, true
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize, c.MaxTextSize, c.Parent = 14, maxPx, l
	l.Parent = parent
	return l
end

local function makeBox(parent: Instance, name: string, order: number, height: number): Frame
	local box = Instance.new("Frame")
	box.Name, box.LayoutOrder, box.ZIndex = name, order, 4
	box.Size, box.BackgroundColor3 = UDim2.new(1, 0, 0, height), CARD_BG
	UiStyle.Round(box, UiStyle.InnerRadius())
	UiStyle.Outline(box)
	box.Parent = parent
	return box
end

function BlobGuideUI.Init()
	local playerGui = Startup.Wait(player, "PlayerGui", "BlobGuideUI")
	local stats = Startup.Wait(player, "leaderstats", "BlobGuideUI")
	local cashValue = stats and Startup.Wait(stats, "Cash", "BlobGuideUI")
	local panel = StoreUI.CreatePanel("Guide", "blue", "Guide")
	if
		not (
			panel
			and playerGui
			and playerGui:IsA("PlayerGui")
			and cashValue
			and cashValue:IsA("IntValue")
		)
	then
		return
	end
	panel.Selectable = false
	local limit = panel:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = GUIDE.MaxSize
	end
	if not UserInputService.TouchEnabled then
		panel.Size = UDim2.new(0.92, 0, 0.78, -40)
	end

	-- 3D wayfinder beam + floating beacon + top HUD chip (client-only visuals).
	local fromAtt, toAtt = Instance.new("Attachment"), Instance.new("Attachment")
	fromAtt.Parent, toAtt.Parent = workspace.Terrain, workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.FaceCamera = fromAtt, toAtt, true
	beam.LightEmission, beam.Width0, beam.Width1 = 0.6, GUIDE.BeamWidth, 0.35
	beam.Color, beam.Enabled, beam.Parent = ColorSequence.new(GUIDE.BeamColor), false, toAtt

	local beacon = Instance.new("BillboardGui")
	beacon.Name, beacon.Adornee, beacon.AlwaysOnTop, beacon.ResetOnSpawn =
		"BlobGuideBeacon", toAtt, true, false
	beacon.Size, beacon.StudsOffsetWorldSpace = UDim2.fromOffset(180, 44), Vector3.new(0, 3, 0)
	beacon.Enabled, beacon.Parent = false, playerGui
	local beaconCard = Instance.new("Frame")
	beaconCard.Size = UDim2.fromScale(1, 1)
	UiStyle.Card(beaconCard)
	beaconCard.Parent = beacon
	local beaconText = makeText(
		beaconCard,
		"",
		UDim2.new(1, -12, 1, -6),
		UDim2.fromOffset(6, 3),
		16,
		Enum.TextXAlignment.Center
	)

	local chip = Instance.new("Frame")
	chip.Name, chip.LayoutOrder, chip.Visible = "BlobGuideChip", 15, false
	chip.Size = UDim2.fromOffset(244, 48)
	UiStyle.Card(chip)
	chip.Parent = PopupQueue.TopBanners()
	local chipLabel = makeText(chip, "", UDim2.new(1, -56, 1, -4), UDim2.fromOffset(10, 2), 15)
	local chipStop = Instance.new("TextButton")
	chipStop.AnchorPoint, chipStop.Position = Vector2.new(1, 0.5), UDim2.new(1, -2, 0.5, 0)
	chipStop.Size, chipStop.Text, chipStop.ZIndex = UDim2.fromOffset(44, 44), "X", 5
	UiStyle.Candy(chipStop, "red")
	chipStop.Parent = chip

	local activeId: string?, activePos: Vector3?, activeName = nil, nil, ""
	local bobTween: Tween? = nil
	local refresh: () -> ()

	local function syncBob()
		if bobTween then
			bobTween:Cancel()
			bobTween = nil
		end
		beacon.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		if activePos and not PopImpact.ReducedMotion() then
			local info = TweenInfo.new(
				GUIDE.BeaconBobSeconds,
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.InOut,
				-1,
				true
			)
			local tween = TweenService:Create(
				beacon,
				info,
				{ StudsOffsetWorldSpace = Vector3.new(0, 3 + GUIDE.BeaconBobStuds, 0) }
			)
			bobTween = tween
			tween:Play()
		end
	end

	local function clearGuide(arrived: boolean)
		activeId, activePos, activeName = nil, nil, ""
		beam.Enabled, beacon.Enabled, chip.Visible = false, false, false
		player:SetAttribute("BlobGuideActive", nil) -- local only: the goal arrow may show again
		syncBob()
		if arrived then
			SoundFx.Play("CoinDing")
		end
		if refresh then
			refresh()
		end
	end

	local function startGuide(id: string)
		if activeId == id then
			SoundFx.Play("Click")
			clearGuide(false)
			return
		end
		-- the first-minute tutorial owns the pointers until it is done
		if player:GetAttribute("TutorialDone") ~= true then
			SoundFx.Play("NoCoins")
			return
		end
		local unlocked = WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld"))
		local _, plotSpawn = PlotSigns.FindOwnPlot(player.UserId)
		local pos, name = BlobGuideMath.TargetPosition(
			id,
			unlocked,
			if plotSpawn then plotSpawn.Position else nil
		)
		if not pos or not name then
			SoundFx.Play("NoCoins")
			return
		end
		activeId, activePos, activeName = id, pos, name
		toAtt.WorldPosition = pos + Vector3.new(0, GUIDE.BeamHeight, 0)
		beaconText.Text = `▼ {name}`
		beacon.Enabled, chip.Visible = true, true
		player:SetAttribute("BlobGuideActive", true) -- one arrow at a time (GoalArrow hides)
		syncBob()
		SoundFx.Play("Click")
		panel.Visible = false
		if refresh then
			refresh()
		end
	end

	chipStop.Activated:Connect(function()
		SoundFx.Play("Click")
		clearGuide(false)
	end)

	makeText(panel, "Worlds", UDim2.new(1, 0, 0, 26), UDim2.new(), 18).LayoutOrder = 1
	type WorldRow = {
		id: string,
		badge: TextLabel,
		info: TextLabel,
		barTrack: Frame,
		barFill: Frame,
		btn: TextButton,
		canGuide: boolean,
	}
	local worldRows: { WorldRow } = {}
	for i, card in BlobGuideMath.WorldCards(1, 0, CHRISTMAS) do
		local box = makeBox(panel, "World_" .. card.id, 10 + i, 92)
		makeText(box, card.name, UDim2.new(1, -124, 0, 26), UDim2.fromOffset(10, 6), 19)
		local badge = makeText(
			box,
			"",
			UDim2.fromOffset(108, 26),
			UDim2.new(1, -116, 0, 6),
			14,
			Enum.TextXAlignment.Center
		)
		badge.BackgroundTransparency, badge.TextColor3 = 0, Color3.new(1, 1, 1)
		badge.TextStrokeColor3, badge.TextStrokeTransparency = UiStyle.Ink, 0
		UiStyle.Round(badge, 10)
		UiStyle.Outline(badge)
		local info = makeText(box, "", UDim2.new(1, -132, 0, 32), UDim2.fromOffset(10, 34), 15)

		local barTrack = Instance.new("Frame")
		barTrack.Position, barTrack.Size = UDim2.fromOffset(10, 70), UDim2.new(1, -134, 0, 12)
		barTrack.BackgroundColor3, barTrack.ZIndex = Color3.fromHex("D9D2E6"), 5
		UiStyle.Round(barTrack)
		UiStyle.Outline(barTrack)
		barTrack.Parent = box
		local barFill = Instance.new("Frame")
		barFill.Size, barFill.ZIndex, barFill.BackgroundColor3 =
			UDim2.fromScale(0, 1), 6, Color3.fromHex("52E58B")
		UiStyle.Round(barFill)
		barFill.Parent = barTrack

		local btn = Instance.new("TextButton")
		btn.AnchorPoint, btn.Position = Vector2.new(1, 1), UDim2.new(1, -8, 1, -8)
		btn.Size, btn.Text, btn.ZIndex = UDim2.fromOffset(112, 46), "Go", 5
		UiStyle.Candy(btn, "green")
		btn.Parent = box

		local row: WorldRow = {
			id = card.id,
			badge = badge,
			info = info,
			barTrack = barTrack,
			barFill = barFill,
			btn = btn,
			canGuide = true,
		}
		btn.Activated:Connect(function()
			if row.canGuide then
				startGuide(card.id)
			else
				SoundFx.Play("NoCoins")
			end
		end)
		table.insert(worldRows, row)
	end

	makeText(panel, "Key Places", UDim2.new(1, 0, 0, 26), UDim2.new(), 18).LayoutOrder = 30
	local placeButtons: { [string]: TextButton } = {}
	for i, place in BlobGuideMath.KeyPlaces(CHRISTMAS) do
		local box = makeBox(panel, "Place_" .. place.Id, 30 + i, 62)
		makeText(
			box,
			`{place.Icon} {place.Name}`,
			UDim2.new(1, -106, 0, 26),
			UDim2.fromOffset(10, 6),
			17
		)
		makeText(box, place.Blurb, UDim2.new(1, -106, 0, 22), UDim2.fromOffset(10, 34), 14)
		local btn = Instance.new("TextButton")
		btn.AnchorPoint, btn.Position = Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0)
		btn.Size, btn.Text, btn.ZIndex = UDim2.fromOffset(88, 46), "Go", 5
		UiStyle.Candy(btn, "green")
		btn.Parent = box
		btn.Activated:Connect(function()
			startGuide(place.Id)
		end)
		placeButtons[place.Id] = btn
	end

	refresh = function()
		if not panel.Visible and not activeId then
			return
		end
		local unlocked = WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld"))
		for i, card in BlobGuideMath.WorldCards(unlocked, cashValue.Value, CHRISTMAS) do
			local row = worldRows[i]
			if not row then
				continue
			end
			local style = STATUS_STYLE[card.status]
			row.canGuide, row.info.Text = card.canGuide, card.summary
			row.badge.Text, row.badge.BackgroundColor3 = style.label, style.color
			row.barTrack.Visible = card.status == "saving" or card.status == "ready"
			row.barFill.Size = UDim2.fromScale(card.progress, 1)
			local guiding = activeId == card.id
			row.btn.Text = if guiding then "Guiding ✓" else card.buttonText
			UiStyle.SetKind(row.btn, if guiding then "gold" else style.kind)
		end
		for id, btn in placeButtons do
			local guiding = activeId == id
			btn.Text = if guiding then "Stop" else "Go"
			UiStyle.SetKind(btn, if guiding then "gold" else "green")
		end
	end

	RunService.Heartbeat:Connect(function()
		local target = activePos
		if not target then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			beam.Enabled = false
			return
		end
		if BlobGuideMath.HasArrived(root.Position, target, GUIDE.ArriveStuds) then
			clearGuide(true)
			return
		end
		fromAtt.WorldPosition = root.Position
		beam.Enabled = true
		chipLabel.Text =
			`➤ {activeName} · {math.round(BlobGuideMath.FlatDistance(root.Position, target))}m`
	end)

	cashValue.Changed:Connect(refresh)
	panel:GetPropertyChangedSignal("Visible"):Connect(refresh)
	player:GetAttributeChangedSignal("UnlockedWorld"):Connect(refresh)
	player:GetAttributeChangedSignal("ReducedMotion"):Connect(syncBob)
	refresh()
end

return table.freeze(BlobGuideUI)
