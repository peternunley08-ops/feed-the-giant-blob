--!strict
-- Picture boards and plaza props (issue #335), client-built like WorldGates and the village:
--   * Plaza boards: How to play, Next world (live progress bar) and Today's tasks (its prompt
--     opens the Task Board panel).
--   * One board beside each world gate: name, price, coin bonus, open or locked.
--   * Props: a bounce pad (FlopController's BouncePad tag), a confetti button (local burst) and a
--     bell (the server's MapBell adds a short sparkle).
-- Spots come from MapBoardsMath (checked by its spec). Each is ground-snapped and skipped with a
-- warning if something solid already stands there.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local MapBoardsMath = require(ReplicatedStorage.Shared.MapBoardsMath)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

local CFG = Config.MapBoards
local WOOD, POST = Color3.fromRGB(145, 96, 56), Color3.fromRGB(108, 70, 42)
local WORLD_ICONS: { [string]: string } = {
	SkyIslands = "☁️",
	HillsideLodge = "🏔️",
	CandyCliffs = "🍭",
	BubbleLagoon = "🫧",
}

local player = Players.LocalPlayer
local MapBoards = {}

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Color = true, size, cf, color
	p.Material, p.CanTouch, p.CastShadow = Enum.Material.SmoothPlastic, false, false
	p.Parent = parent
	return p
end

-- Big white words with a thick ink outline: readable from far away on any board colour.
local function words(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Position, l.Size = 1, UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	l.Font, l.Text, l.TextScaled, l.TextColor3 = UiStyle.Font, value, true, Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = UiStyle.Ink, 4, l
	l.Parent = parent
	return l
end

-- True when a solid part (not the ground, a character or our own build) fills `box`.
local function blocked(folder: Folder, surfaces: { Instance }, box: CFrame, size: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { folder, table.unpack(surfaces) }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	for _, part in workspace:GetPartBoundsInBox(box, size, params) do
		if part.CanCollide then
			return true
		end
	end
	return false
end

-- Ground-snapped base CFrame for a spot, or nil if the spot is taken.
local function place(
	folder: Folder,
	surfaces: { Instance },
	spot: MapBoardsMath.Spot,
	footprint: Vector3
): CFrame?
	local y = GroundSnap.fit(GroundSnap.sample({ spot.cframe.Position }, surfaces))
	local base = spot.cframe + Vector3.new(0, y, 0)
	if blocked(folder, surfaces, base * CFrame.new(0, 1 + footprint.Y / 2, 0), footprint) then
		warn(`[MapBoards] skipped {spot.id}: something already stands there`)
		return nil
	end
	return base
end

-- A wooden board on two posts with a colourful card on its front face.
local function board(folder: Folder, name: string, base: CFrame, kind: string): (Part, Frame)
	local size = CFG.BoardSize
	local panel = block(folder, size, base * CFrame.new(0, CFG.BoardLift + size.Y / 2, 0), WOOD)
	panel.Name, panel.Material = name, Enum.Material.Wood
	local postH = CFG.BoardLift + size.Y * 0.75
	for _, side in { -1, 1 } do
		local cf = base * CFrame.new(side * (size.X / 2 - 1), postH / 2, size.Z)
		block(panel, Vector3.new(0.5, postH, 0.5), cf, POST).Material = Enum.Material.Wood
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud =
		Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	gui.LightInfluence, gui.MaxDistance, gui.Parent = 0, CFG.ViewDistance, panel
	local card = Instance.new("Frame")
	card.Position, card.Size = UDim2.fromScale(0.03, 0.05), UDim2.fromScale(0.94, 0.9)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	UiStyle.Round(card)
	UiStyle.Outline(card)
	UiStyle.Gradient(card, kind)
	card.Parent = gui
	return panel, card
end

local function prompt(parent: Part, action: string, onTrigger: () -> ())
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.MaxActivationDistance, p.RequiresLineOfSight = action, 10, false
	p.Parent = parent
	p.Triggered:Connect(onTrigger)
end

-- Same sibling rule as TaskBoardUI's tracker: one HUD panel open at a time.
local function openPanel(name: string)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local hud = gui and gui:FindFirstChild("BlobHUD")
	local panel = hud and hud:FindFirstChild(name)
	if not hud or not panel or not panel:IsA("GuiObject") then
		return
	end
	for _, sibling in hud:GetChildren() do
		if
			sibling ~= panel
			and (
				sibling:IsA("ScrollingFrame")
				or (sibling:IsA("GuiObject") and sibling.Name == "UpgradesPanel")
			)
		then
			sibling.Visible = false
		end
	end
	panel.Visible = true
	SoundFx.Play("Click")
end

local function howTo(card: Frame)
	words(card, "🍎", 0.03, 0.06, 0.2, 0.4)
	words(card, "Throw food at your blob!", 0.25, 0.06, 0.72, 0.4)
	words(card, "💥", 0.03, 0.54, 0.2, 0.4)
	words(card, "Pop it for coins! 🪙", 0.25, 0.54, 0.72, 0.4)
end

local function nextWorld(card: Frame, cash: IntValue)
	words(card, "🌍 Next world", 0.05, 0.04, 0.9, 0.3)
	local info = words(card, "", 0.05, 0.36, 0.9, 0.26)
	local bar = Instance.new("Frame")
	bar.Position, bar.Size, bar.BackgroundColor3 =
		UDim2.fromScale(0.06, 0.68), UDim2.fromScale(0.88, 0.24), UiStyle.Ink
	UiStyle.Round(bar)
	bar.Parent = card
	local fill = Instance.new("Frame")
	fill.BackgroundColor3, fill.BorderSizePixel = Color3.fromRGB(110, 247, 154), 0
	UiStyle.Round(fill)
	fill.Parent = bar
	local count = words(bar, "", 0, 0.08, 1, 0.84)
	local function refresh()
		local _, entry =
			WorldMath.NextWorld(WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld")))
		bar.Visible = entry ~= nil
		if not entry then
			info.Text = "All worlds open! 🎉"
			return
		end
		info.Text = `{entry.Name}: 🪙 {MegaPopMath.Commas(entry.Price)} · ×{Bonuses.FormatMult(
			entry.CoinMultiplier
		)}`
		fill.Size = UDim2.fromScale(math.clamp(cash.Value / math.max(entry.Price, 1), 0, 1), 1)
		count.Text = `{MegaPopMath.Commas(math.min(cash.Value, entry.Price))} / {MegaPopMath.Commas(
			entry.Price
		)}`
	end
	cash.Changed:Connect(refresh)
	player:GetAttributeChangedSignal("UnlockedWorld"):Connect(refresh)
	refresh()
end

-- Up to three rows from the TaskBoardJson attribute TaskBoardUI already reads.
local function tasks(card: Frame)
	words(card, "📋 Today's tasks", 0.05, 0.04, 0.9, 0.28)
	local lines = {
		words(card, "", 0.06, 0.36, 0.88, 0.19),
		words(card, "", 0.06, 0.57, 0.88, 0.19),
		words(card, "", 0.06, 0.78, 0.88, 0.19),
	}
	local function refresh()
		local raw = player:GetAttribute("TaskBoardJson")
		local ok, data =
			pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "")
		local rows = if ok
				and typeof(data) == "table"
				and typeof(data.tasks) == "table"
			then data.tasks
			else {}
		for i, line in lines do
			local row = rows[i]
			if typeof(row) ~= "table" or typeof(row.title) ~= "string" then
				line.Text = ""
				continue
			end
			local progress, target = tonumber(row.progress) or 0, tonumber(row.target) or 1
			line.Text = if row.claimed or progress >= target
				then `✅ {row.title}`
				else `⬜ {row.title} {progress}/{target}`
		end
		if lines[1].Text == "" then
			lines[1].Text = "Tap to see them!"
		end
	end
	player:GetAttributeChangedSignal("TaskBoardJson"):Connect(refresh)
	refresh()
end

local function gateBoard(card: Frame, entry: WorldMath.WorldEntry, index: number)
	words(card, `{WORLD_ICONS[entry.Id] or "🌍"} {entry.Name}`, 0.05, 0.05, 0.9, 0.34)
	local mult = Bonuses.FormatMult(entry.CoinMultiplier)
	words(card, `🪙 {MegaPopMath.Commas(entry.Price)} · ×{mult} coins`, 0.05, 0.42, 0.9, 0.26)
	local status = words(card, "", 0.05, 0.72, 0.9, 0.22)
	local function refresh()
		local open = WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld")) >= index
		status.Text = if open then "Open! ✅" else "Locked 🔒"
	end
	player:GetAttributeChangedSignal("UnlockedWorld"):Connect(refresh)
	refresh()
end

local function bouncePad(folder: Folder, base: CFrame)
	local cf = base * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local pad = block(
		folder,
		Vector3.new(0.6, CFG.BounceSize, CFG.BounceSize),
		cf,
		Color3.fromRGB(255, 133, 192)
	)
	pad.Name, pad.Shape, pad.Material, pad.CanTouch =
		"PlazaBouncePad", Enum.PartType.Cylinder, Enum.Material.Neon, true
	pad:SetAttribute("BouncePower", CFG.BouncePower)
	CollectionService:AddTag(pad, "BouncePad")
end

local function confettiButton(folder: Folder, base: CFrame)
	block(folder, Vector3.new(2, 2.6, 2), base * CFrame.new(0, 1.3, 0), UiStyle.Cream).Name =
		"ConfettiStand"
	local cf = base * CFrame.new(0, 2.9, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local button = block(folder, Vector3.new(0.6, 1.6, 1.6), cf, Color3.fromRGB(229, 53, 90))
	button.Name, button.Shape, button.Material =
		"ConfettiButton", Enum.PartType.Cylinder, Enum.Material.Neon
	local burst = Instance.new("ParticleEmitter")
	burst.Enabled, burst.Lifetime, burst.Speed =
		false, NumberRange.new(1.2, 2), NumberRange.new(18, 28)
	burst.SpreadAngle, burst.Acceleration = Vector2.new(40, 40), Vector3.new(0, -30, 0)
	burst.Size, burst.Rotation = NumberSequence.new(0.35), NumberRange.new(0, 360)
	burst.RotSpeed = NumberRange.new(-200, 200)
	burst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 106)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(93, 199, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 133, 192)),
	})
	burst.Parent = button
	local lastAt = -math.huge
	prompt(button, "Pop confetti!", function()
		if os.clock() - lastAt < CFG.ConfettiCooldownSeconds then
			return
		end
		lastAt = os.clock()
		burst:Emit(if PopImpact.ReducedMotion() then CFG.ConfettiCount // 4 else CFG.ConfettiCount)
		SoundFx.Play("TierSparkle", button.Position)
	end)
end

local function bell(folder: Folder, base: CFrame, ring: RemoteEvent)
	block(folder, Vector3.new(0.5, 6, 0.5), base * CFrame.new(0, 3, 0), POST).Material =
		Enum.Material.Wood
	block(folder, Vector3.new(0.5, 0.5, 2.6), base * CFrame.new(0, 6, -1), POST).Material =
		Enum.Material.Wood
	local gold = block(
		folder,
		Vector3.new(1.8, 1.8, 1.8),
		base * CFrame.new(0, 4.9, -2),
		Color3.fromRGB(255, 183, 36)
	)
	gold.Name, gold.Shape, gold.Material = "PlazaBell", Enum.PartType.Ball, Enum.Material.Metal
	prompt(gold, "Ring for sparkles!", function()
		ring:FireServer()
		SoundFx.Play("CoinDing", gold.Position, 1, 0.6)
	end)
end

local function build(
	folder: Folder,
	spot: MapBoardsMath.Spot,
	base: CFrame,
	cash: IntValue,
	ring: RemoteEvent
)
	if spot.id == "Bounce" then
		bouncePad(folder, base)
	elseif spot.id == "Bell" then
		bell(folder, base, ring)
	elseif spot.id == "Confetti" then
		confettiButton(folder, base)
	elseif spot.id == "HowTo" then
		local _, card = board(folder, "HowToBoard", base, "green")
		howTo(card)
	elseif spot.id == "NextWorld" then
		local _, card = board(folder, "NextWorldBoard", base, "purple")
		nextWorld(card, cash)
	elseif spot.id == "Tasks" then
		local panel, card = board(folder, "TasksBoard", base, "blue")
		tasks(card)
		prompt(panel, "Open tasks", function()
			openPanel("Tasks")
		end)
	else
		local index = WorldMath.IndexById(spot.id)
		local entry = if index then WorldMath.ByIndex(index) else nil
		if index and entry then
			local panel, card = board(folder, entry.Id .. "Board", base, "orange")
			gateBoard(card, entry, index)
			prompt(panel, "Worlds", function()
				openPanel("Worlds")
			end)
		end
	end
end

function MapBoards.Init()
	local stats = Startup.Wait(player, "leaderstats", "MapBoards")
	local cash = stats and Startup.Wait(stats, "Cash", "MapBoards")
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "MapBoards")
	local ring = remotes and Startup.Wait(remotes, RemoteNames.RingBell, "MapBoards")
	if not cash or not cash:IsA("IntValue") or not ring or not ring:IsA("RemoteEvent") then
		return
	end
	-- shortcut: a fixed wait for the client-built gates and worlds; use a ready signal if they get slower.
	Startup.Wait(workspace, "WorldGates", "MapBoards")
	task.wait(CFG.BuildDelaySeconds)

	local surfaces: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(surfaces, ground)
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "MapBoards", workspace

	local boardBox = Vector3.new(CFG.BoardSize.X, CFG.BoardLift + CFG.BoardSize.Y - 1, 2)
	local propBox = Vector3.new(CFG.FunSideStuds, 5, CFG.FunSideStuds)
	for _, spot in MapBoardsMath.Spots() do
		local isProp = spot.id == "Bounce" or spot.id == "Bell" or spot.id == "Confetti"
		local base = place(folder, surfaces, spot, if isProp then propBox else boardBox)
		if base then
			build(folder, spot, base, cash, ring)
		end
	end
end

return MapBoards
