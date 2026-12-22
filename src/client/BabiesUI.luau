--!strict

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BabyDressUI = require(script.Parent.BabyDressUI)
local BabyMath = require(ReplicatedStorage.Shared.BabyMath)
local BabyHatchLook = require(script.Parent.BabyHatchLook)
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

type Egg = { Id: string, HatchAt: number }
type EggButton = { Button: TextButton, SecondsLeft: number? }
type Visual = EggButton & { Part: Part, Base: CFrame }

local BabiesUI = {}
local ink = Color3.fromRGB(32, 28, 54)
local tile = UiStyle.Raised
local white = Color3.new(1, 1, 1)
local mint = Color3.fromRGB(144, 255, 199)
local colors = {
	Common = Color3.fromRGB(227, 220, 245),
	Uncommon = mint,
	Rare = Color3.fromRGB(137, 213, 255),
	Epic = Color3.fromRGB(227, 166, 255),
	Legendary = Color3.fromRGB(255, 219, 120),
	Mythic = Color3.fromRGB(120, 255, 240),
}

local function round(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = parent
end

local function row(
	parent: Instance,
	caption: string,
	height: number,
	clickable: boolean?
): TextLabel | TextButton
	local item = if clickable then Instance.new("TextButton") else Instance.new("TextLabel")
	item.Size = UDim2.new(1, 0, 0, height)
	item.BackgroundColor3 = tile
	item.TextColor3 = white
	item.TextStrokeColor3 = ink
	item.TextStrokeTransparency = 0.35
	item.Font = Enum.Font.GothamBold
	item.TextSize = 14
	item.TextWrapped = true
	item.Text = caption
	round(item)
	item.Parent = parent
	return item
end

local function list(parent: GuiObject)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
end

local function section(parent: GuiObject, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = order
	frame.Parent = parent
	return frame
end

local function clear(parent: GuiObject)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function decode(player: Player, attribute: string): { any }
	local raw = player:GetAttribute(attribute)
	if typeof(raw) == "string" then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(data) == "table" then
			return data
		end
	end
	return {}
end

local function stats(rarity: typeof(Config.BabyRarities[1])): string
	return ("%g%% mass every %gs\n+%g%% POP payout"):format(
		rarity.MassShare * 100,
		rarity.IntervalSeconds,
		rarity.PopPayoutBonus * 100
	)
end

local function findPad(player: Player): (BasePart?, BasePart?)
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		local pad = plot:FindFirstChild("Pad")
		local spawn = plot:FindFirstChild("PlotSpawn")
		if
			blob
			and blob:GetAttribute("OwnerUserId") == player.UserId
			and pad
			and pad:IsA("BasePart")
			and spawn
			and spawn:IsA("BasePart")
		then
			return pad, spawn
		end
	end
	return nil, nil
end

function BabiesUI.Init()
	local player = Players.LocalPlayer
	local playerGui = Startup.Wait(player, "PlayerGui", "BabiesUI")
	local remote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "BabiesUI"),
		RemoteNames.HatchEgg,
		"BabiesUI"
	)
	if not playerGui or not remote or not remote:IsA("RemoteEvent") then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BabiesUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = playerGui
	local toggle = row(gui, "My Blobs", 34, true) :: TextButton
	local hud = Startup.Wait(playerGui, "BlobHUD", "BabiesUI")
	if hud and hud:IsA("ScreenGui") then
		UiStyle.DockMenu(hud, toggle, "Babies", "pink")
	end

	local panel = Instance.new("Frame")
	-- PopupQueue hides the Daily, Invite and other cards while a panel with this name is open.
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 164)
	panel.Size = UDim2.new(1, -24, 0.46, 0)
	if UiStyle.TouchLayout() then
		UiStyle.FitTouchPanel(panel)
	end
	panel.Visible = false
	UiStyle.Card(panel)
	panel.Parent = gui
	if hud and hud:IsA("ScreenGui") then
		UiStyle.RegisterPanel(hud, panel)
	end
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 420)
	limit.Parent = panel
	-- The header stays put; only the body below it scrolls (#388).
	local header = UiStyle.Header(panel, "My Blobs", "pink", function()
		panel.Visible = false
	end)
	header.Position = UDim2.fromOffset(8, 8)
	header.Size = UDim2.new(1, -16, 0, Config.Ui.HeaderPx)
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(8, Config.Ui.HeaderPx + 14)
	body.Size = UDim2.new(1, -12, 1, -(Config.Ui.HeaderPx + 22))
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = UiStyle.SubText
	body.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	body.Selectable = false
	body.Parent = panel
	list(body)
	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			panel.Visible = false
		end
	end)

	row(
		body,
		("Blob Collection\nFree every %gth POP!\n%s"):format(
			Config.EggEveryPops,
			BabyMath.OddsLines(BabyMath.FreeOdds())
		),
		150
	)
	local equipRemote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "BabiesUI"),
		RemoteNames.EquipBaby,
		"BabiesUI"
	)
	if not equipRemote or not equipRemote:IsA("RemoteEvent") then
		return
	end
	local goldenRemote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "BabiesUI"),
		RemoteNames.BuyGoldenEgg,
		"BabiesUI"
	)
	if not goldenRemote or not goldenRemote:IsA("RemoteEvent") then
		return
	end
	-- Golden Egg (issue #279, #290): odds live on a non-button label above a two-tap buy button.
	local goldenBox = section(body, 1)
	list(goldenBox)
	local goldenOddsLabel = row(goldenBox, "", 130) :: TextLabel
	goldenOddsLabel.LayoutOrder = 1
	local golden = row(goldenBox, "", 56, true) :: TextButton
	golden.LayoutOrder = 2
	UiStyle.Candy(golden, "gold")
	local goldenNote: string? = nil
	local confirmUntil = 0
	local confirmToken = 0
	local function refreshGolden()
		goldenBox.Visible = player:GetAttribute("GoldenEggAllowed") == true
		local bought = player:GetAttribute("GoldenEggs")
		local count = if typeof(bought) == "number" then bought else 0
		local pityIn = Config.GoldenEgg.PityEvery - count % Config.GoldenEgg.PityEvery
		local pityText = if pityIn == 1
			then "Next one is Epic+!"
			else ("Epic+ in %d eggs"):format(pityIn)
		goldenOddsLabel.Text = ("Golden Egg Odds\n%s\n%s"):format(
			BabyMath.OddsLines(BabyMath.GoldenOdds(pityIn == 1)),
			pityText
		)
		local priceText = MegaPopMath.Commas(Config.GoldenEgg.Price)
		local confirming = os.clock() < confirmUntil
		if confirming then
			golden.Text = ("Tap again to buy · %s coins"):format(priceText)
		elseif goldenNote then
			golden.Text = goldenNote
		else
			golden.Text = ("Buy Golden Egg · %s coins"):format(priceText)
		end
		UiStyle.SetKind(golden, if confirming then "green" else "gold")
	end
	local notes = {
		full = "Nest is full! Hatch an egg first.",
		coins = "Not enough coins yet!",
		error = "Try again in a moment.",
		policy = "Golden Eggs aren't available for you.",
	}
	goldenRemote.OnClientEvent:Connect(function(status)
		local note = notes[status]
		goldenNote = note
		if note then
			SoundFx.Play("NoCoins")
		end
		refreshGolden()
		if note then
			task.delay(2.5, function()
				if goldenNote == note then
					goldenNote = nil
					refreshGolden()
				end
			end)
		end
	end)
	golden.Activated:Connect(function()
		local shouldBuy, nextUntil = BabyMath.GoldenTap(confirmUntil, os.clock())
		confirmToken += 1
		local token = confirmToken
		confirmUntil = nextUntil
		if shouldBuy then
			refreshGolden()
			goldenRemote:FireServer()
		else
			goldenNote = nil
			refreshGolden()
			task.delay(Config.GoldenEgg.ConfirmSeconds, function()
				if confirmToken == token then
					confirmUntil = 0
					refreshGolden()
				end
			end)
		end
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible and confirmUntil > 0 then
			confirmToken += 1
			confirmUntil = 0
			refreshGolden()
		end
	end)
	player:GetAttributeChangedSignal("GoldenEggAllowed"):Connect(refreshGolden)
	player:GetAttributeChangedSignal("GoldenEggs"):Connect(refreshGolden)
	refreshGolden()
	local dressRemote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "BabiesUI"),
		RemoteNames.DressBaby,
		"BabiesUI"
	)
	if not dressRemote or not dressRemote:IsA("RemoteEvent") then
		return
	end
	local mergeRemote = Startup.Wait(dressRemote.Parent, RemoteNames.MergeBaby, "BabiesUI")
	if not mergeRemote or not mergeRemote:IsA("RemoteEvent") then
		return
	end
	local equipment = section(body, 2)
	list(equipment)
	local dressing: string? = nil -- the baby whose Dress rows are open
	local mergeConfirm: string? = nil
	local function refreshEquipment()
		clear(equipment)
		local hint = row(equipment, "Walk with your Blobs and deliver food to level them up.", 44)
		hint.LayoutOrder = -1
		local equipped = decode(player, "EquippedBabiesJson")
		local owned = decode(player, "BabiesJson")
		local spareCopies: { [string]: number } = {}
		for _, copy in owned do
			if not copy.Golden and not table.find(equipped, copy.InstanceId) then
				spareCopies[copy.BabyId] = (spareCopies[copy.BabyId] or 0) + 1
			end
		end
		for index, baby in owned do
			local slot = table.find(equipped, baby.InstanceId)
			local button = row(
				equipment,
				("%s · Lv %d · %d Power\n%s"):format(
					(if baby.Golden then "Golden " else "") .. baby.BabyId,
					BabyMath.Level(baby.Feedings),
					BabyMath.Power(baby),
					if slot then "Send home" else "Follow me"
				),
				48,
				true
			) :: TextButton
			UiStyle.Candy(button, if slot then "green" else "purple")
			button.LayoutOrder = index * 100
			local open = dressing == baby.InstanceId
			local dress =
				row(equipment, if open then "Done dressing" else "Dress", 30, true) :: TextButton
			UiStyle.Candy(dress, "pink")
			dress.LayoutOrder = index * 100 + 1
			dress.Activated:Connect(function()
				dressing = if open then nil else baby.InstanceId
				refreshEquipment()
			end)
			if open then
				BabyDressUI.Rows(equipment, baby, index * 100 + 1, dressRemote)
			end
			local spares = (spareCopies[baby.BabyId] or 0) - (if slot then 0 else 1)
			local needed = Config.BabyPower.GoldenCopies - 1
			if not baby.Golden and spares >= needed then
				local confirm = mergeConfirm == baby.InstanceId
				local text = if confirm
					then ("Use %d copies to make %s Golden?"):format(needed, baby.BabyId)
					else "Make Golden · 2x Power"
				local merge = row(equipment, text, 44, true) :: TextButton
				UiStyle.Candy(merge, "gold")
				merge.LayoutOrder = index * 100 + 99
				merge.Activated:Connect(function()
					mergeConfirm = if confirm then nil else baby.InstanceId
					if confirm then
						mergeRemote:FireServer(baby.InstanceId)
					end
					refreshEquipment()
				end)
			end
			button.Activated:Connect(function()
				local current = decode(player, "EquippedBabiesJson")
				local currentSlot = table.find(current, baby.InstanceId)
				if currentSlot then
					equipRemote:FireServer("", currentSlot)
				else
					local dexRows = 0
					for _ in decode(player, "DexRowsJson") :: any do
						dexRows += 1
					end
					local maxSlots = BabyMath.SlotCount(player:GetAttribute("BigBangs"), dexRows)
					if #current < maxSlots then
						equipRemote:FireServer(baby.InstanceId, #current + 1)
					end
				end
			end)
		end
	end
	local pending = section(body, 3)
	local collection = section(body, 4)
	list(pending)
	list(collection)
	-- Babies book (#361): every species has a tile, greyed until hatched. A species hatched
	-- since the book was last closed wears a NEW! stamp; what you own at join is not new.
	local seenSpecies: { [string]: number }? = nil
	local function refreshCollection()
		clear(collection)
		local counts: { [string]: number } = {}
		local found = 0
		for _, baby in decode(player, "BabiesJson") do
			if not counts[baby.BabyId] then
				found += 1
			end
			counts[baby.BabyId] = (counts[baby.BabyId] or 0) + 1
		end
		-- Latch only once the save has synced, so babies owned at join never look new.
		if not seenSpecies and player:GetAttribute("BabiesJson") ~= nil then
			seenSpecies = table.clone(counts)
		end
		local seen = seenSpecies or counts
		local total = 1 -- the daily-goal baby lives outside every Babies list
		for _, rarity in Config.BabyRarities do
			total += #rarity.Babies
		end
		row(collection, ("Blob book · %d / %d found"):format(found, total), 26).LayoutOrder = 0
		for order, rarity in Config.BabyRarities do
			local group = section(collection, order)
			list(group)
			row(group, rarity.Id, 26).TextColor3 = colors[rarity.Id]
			local names = rarity.Babies
			if rarity.Id == Config.DailyGoal.Rarity then
				names = table.clone(names)
				table.insert(names, Config.DailyGoal.BabyId)
			end
			local grid = section(group, 1)
			grid.AutomaticSize = Enum.AutomaticSize.None
			grid.Size = UDim2.new(1, 0, 0, math.ceil(#names / 2) * 74 - 6)
			local layout = Instance.new("UIGridLayout")
			layout.CellSize = UDim2.new(0.5, -3, 0, 68)
			layout.CellPadding = UDim2.fromOffset(6, 6)
			layout.FillDirectionMaxCells = 2
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = grid
			for index, name in names do
				local count = counts[name]
				local species = BabySpecies[name]
				local how = if species and species.How then species.How else "Hatch it from an egg"
				for _, goal in Config.MythicGoals do
					if goal.BabyId == name and not count then
						local progress = player:GetAttribute("Mythic" .. goal.Stat) or 0
						how ..= (" (%d/%d)"):format(math.min(progress, goal.Need), goal.Need)
					end
				end
				local card = row(
					grid,
					if count
						then ("%s ×%d\n%s"):format(name, count, stats(rarity))
						else ("%s\n%s"):format(name, how),
					68
				)
				card.LayoutOrder = index
				card.TextColor3 = if count then colors[rarity.Id] else Color3.fromRGB(155, 147, 174)
				card.BackgroundTransparency = if count then 0 else 0.45
				if count and not seen[name] then
					local stamp = Instance.new("TextLabel")
					stamp.Name = "New"
					stamp.AnchorPoint = Vector2.new(1, 0)
					stamp.Position = UDim2.new(1, -4, 0, 4)
					stamp.Size = UDim2.fromOffset(40, 18)
					stamp.BackgroundColor3 = Color3.fromRGB(255, 92, 140)
					stamp.TextColor3 = white
					stamp.Font = Enum.Font.GothamBlack
					stamp.TextSize = 12
					stamp.Text = "NEW!"
					stamp.Rotation = 8
					round(stamp)
					stamp.Parent = card
				end
			end
		end
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible and seenSpecies then
			seenSpecies = nil -- closing the book clears every NEW! stamp
			refreshCollection()
		end
	end)

	local eggs: { Egg } = {}
	local buttons: { EggButton } = {}
	local visuals: { Visual } = {}
	local currentPad: BasePart? = nil
	local sentAt = -math.huge
	local function hatch(id: string)
		local now = workspace:GetServerTimeNow()
		if now - sentAt < 1 then
			return
		end
		for index, egg in decode(player, "EggsJson") do
			if egg.Id == id and now >= egg.HatchAt then
				sentAt = now
				remote:FireServer(index)
				return
			end
		end
	end

	local function place(pad: BasePart?, spawn: BasePart?)
		for _, visual in visuals do
			visual.Part:Destroy()
		end
		table.clear(visuals)
		currentPad = pad
		if not pad or not spawn then
			return
		end
		local delta = spawn.Position - pad.Position
		local facing = CFrame.lookAlong(pad.Position, Vector3.new(delta.X, 0, delta.Z))
		for index, egg in eggs do
			local base = facing
				* CFrame.new((index - (#eggs + 1) / 2) * 2.7, pad.Size.Y / 2 + 1, -14)
			local part = Instance.new("Part")
			part.Name = "BabyEgg"
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(1.55, 2, 1.55)
			part.Color = Color3.fromRGB(223, 179, 255)
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CFrame = base
			part.Parent = pad
			local overhead = Instance.new("BillboardGui")
			overhead.ResetOnSpawn = false
			overhead.Active = true
			overhead.Adornee = part
			overhead.Size = UDim2.fromOffset(106, 46)
			overhead.StudsOffsetWorldSpace = Vector3.new(0, 1.9 + index % 2 * 1.3, 0)
			overhead.MaxDistance = 28
			overhead.Parent = playerGui
			part.Destroying:Connect(function()
				overhead:Destroy()
			end)
			local button = row(overhead, "", 46, true) :: TextButton
			button.Activated:Connect(function()
				hatch(egg.Id)
			end)
			visuals[index] = { Part = part, Button = button, Base = base }
		end
	end

	local function update(now: number)
		for index, egg in eggs do
			local left = math.max(0, math.ceil(egg.HatchAt - now))
			local pendingEgg = buttons[index]
			local visual = visuals[index]
			local pendingChanged = pendingEgg.SecondsLeft ~= left
			if not pendingChanged and (not visual or visual.SecondsLeft == left) then
				continue
			end
			local ready = left == 0
			local countdown = ("Hatching %d:%02d"):format(left // 60, left % 60)
			local color = if ready then mint else white
			if pendingChanged then
				pendingEgg.SecondsLeft = left
				pendingEgg.Button.Text = ("Egg %d · %s"):format(
					index,
					if ready then "Hatch!" else countdown
				)
				pendingEgg.Button.Interactable = ready
				UiStyle.SetKind(pendingEgg.Button, if ready then "green" else "grey")
			end
			if visual and visual.SecondsLeft ~= left then
				visual.SecondsLeft = left
				visual.Button.Text = if ready then "READY!\nTap to Hatch!" else countdown
				visual.Button.Interactable = ready
				visual.Button.TextColor3 = color
				visual.Part.Material = if ready
					then Enum.Material.Neon
					else Enum.Material.SmoothPlastic
			end
		end
	end

	local function refreshEggs()
		eggs = decode(player, "EggsJson")
		clear(pending)
		table.clear(buttons)
		row(pending, ("Pending Eggs · %d/%d"):format(#eggs, Config.MaxPendingEggs), 26)
		for index, egg in eggs do
			local button = row(pending, "", 56, true) :: TextButton
			UiStyle.Candy(button, "grey")
			button.LayoutOrder = index
			button.Activated:Connect(function()
				hatch(egg.Id)
			end)
			buttons[index] = { Button = button }
		end
		place(findPad(player))
		update(workspace:GetServerTimeNow())
	end

	local reveal: TextLabel? = nil
	local lastEvent = player:GetAttribute("LastHatchedEventId")
	player:GetAttributeChangedSignal("LastHatchedEventId"):Connect(function()
		local event = player:GetAttribute("LastHatchedEventId")
		task.defer(function()
			if
				event == nil
				or event == lastEvent
				or event ~= player:GetAttribute("LastHatchedEventId")
			then
				return
			end
			lastEvent = event
			local baby = player:GetAttribute("LastHatchedBabyId")
			local rarityId = player:GetAttribute("LastHatchedRarity")
			if typeof(baby) ~= "string" then
				return
			end
			for _, rarity in Config.BabyRarities do
				local exclusive = baby == Config.DailyGoal.BabyId
					and rarity.Id == Config.DailyGoal.Rarity
				if rarity.Id ~= rarityId or not (exclusive or table.find(rarity.Babies, baby)) then
					continue
				end
				if reveal then
					reveal:Destroy()
				end
				local card = row(gui, "╱╲╱\nEgg cracking…", 90) :: TextLabel
				reveal = card
				card.AnchorPoint = Vector2.new(0.5, 0)
				card.Position = UDim2.new(0.5, 0, 0, 164)
				card.Size = UDim2.new(1, -40, 0, 90)
				card.ZIndex = 5
				local cap = Instance.new("UISizeConstraint")
				cap.MaxSize = Vector2.new(340, 90)
				cap.Parent = card
				local reduced = PopImpact.ReducedMotion()
				if rarity.Id == "Mythic" then
					card.Text = "Mythic goal complete!"
				else
					SoundFx.Play("EggCrack")
				end
				if not reduced then
					card.Rotation = -6
					TweenService
						:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Rotation = 0 })
						:Play()
				end
				task.delay(0.25, function()
					if reveal == card then
						SoundFx.Play("BabySqueak")
						card.Text = ("★ New Blob! %s (%s) ★\n%s"):format(
							baby,
							rarity.Id,
							stats(rarity)
						)
						card.TextColor3 = ink
						local species = BabySpecies[baby]
						if species then
							local caption = card:Clone()
							caption:ClearAllChildren()
							caption.AnchorPoint = Vector2.zero
							caption.Position = UDim2.fromScale(0.27, 0)
							caption.Size = UDim2.fromScale(0.73, 1)
							caption.BackgroundTransparency = 1
							caption.Parent = card
							card.Text = ""
							BabyHatchLook.Show(card, baby, species, reduced)
						end
						if reduced then
							card.BackgroundColor3 = colors[rarity.Id]
							return
						end
						card.BackgroundColor3 = white
						for index = 1, 8 do
							local sparkle = row(card, "★", 20) :: TextLabel
							sparkle.Size = UDim2.fromOffset(20, 20)
							sparkle.AnchorPoint = Vector2.new(0.5, 0.5)
							sparkle.Position = UDim2.fromScale(0.5, 0.5)
							sparkle.BackgroundTransparency = 1
							sparkle.TextColor3 = colors[rarity.Id]
							sparkle.ZIndex = card.ZIndex + 1
							local angle = index * math.pi / 4
							TweenService:Create(sparkle, TweenInfo.new(0.7), {
								Position = UDim2.fromScale(
									0.5 + math.cos(angle) * 0.48,
									0.5 + math.sin(angle) * 0.64
								),
								TextTransparency = 1,
							}):Play()
						end
						TweenService
							:Create(
								card,
								TweenInfo.new(0.45),
								{ BackgroundColor3 = colors[rarity.Id] }
							)
							:Play()
					end
				end)
				task.delay(3.5, function()
					if reveal == card then
						reveal = nil
						card:Destroy()
					end
				end)
				break
			end
		end)
	end)

	player:GetAttributeChangedSignal("EggsJson"):Connect(refreshEggs)
	for _, goal in Config.MythicGoals do
		player:GetAttributeChangedSignal("Mythic" .. goal.Stat):Connect(refreshCollection)
	end
	player:GetAttributeChangedSignal("BabiesJson"):Connect(refreshCollection)
	player:GetAttributeChangedSignal("BabiesJson"):Connect(function()
		mergeConfirm = nil
		refreshEquipment()
	end)
	player:GetAttributeChangedSignal("EquippedBabiesJson"):Connect(refreshEquipment)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then
			mergeConfirm = nil
		else
			refreshEquipment()
		end
	end)
	player:GetAttributeChangedSignal("BabyOutfitsJson"):Connect(refreshEquipment)
	player:GetAttributeChangedSignal("Cosmetics"):Connect(refreshEquipment)
	refreshEquipment()
	refreshEggs()
	refreshCollection()
	local lastSecond = -1
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		local second = math.floor(now)
		if second ~= lastSecond then
			lastSecond = second
			local pad, spawn = findPad(player)
			if pad ~= currentPad then
				place(pad, spawn)
			end
			update(now)
			for _, visual in visuals do
				-- EggTick's MinInterval keeps several ready eggs to one soft tick.
				if visual.SecondsLeft == 0 then
					SoundFx.Play("EggTick", visual.Part.Position)
				end
			end
		end
		for index, visual in visuals do
			visual.Part.CFrame = visual.Base * CFrame.Angles(0, 0, math.sin(now * 3 + index) * 0.09)
		end
	end)
end

return table.freeze(BabiesUI)
