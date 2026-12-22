--!strict

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local UiStyle = require(script.Parent.UiStyle)

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnackStandMath = require(ReplicatedStorage.Shared.SnackStandMath)
local SnackStandOffers = require(ReplicatedStorage.Shared.SnackStandOffers)

local INK = Color3.fromRGB(48, 27, 66)
local CREAM = Color3.fromRGB(255, 249, 230)
local PINK = Color3.fromRGB(255, 114, 170)
local MINT = Color3.fromRGB(113, 241, 194)
local GOLD = Color3.fromRGB(255, 216, 94)
local SLOT_KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
local CLOSE_ACTION = "CloseSnackStand"
-- Modal: header strip, a one-line restock clock, then the scrolling stock rows.
local ROWS_TOP = 8 + Config.Ui.HeaderPx + 22

local function style(object: GuiObject, color: Color3)
	object.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = object
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = INK
	stroke.Thickness = 2
	stroke.Parent = object
end

local function label(
	parent: Instance,
	caption: string,
	size: UDim2,
	position: UDim2,
	fontSize: number
): TextLabel
	local text = Instance.new("TextLabel")
	text.Size = size
	text.Position = position
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = INK
	text.TextSize = fontSize
	text.Text = caption
	text.Parent = parent
	return text
end

local function candyButton(
	parent: Instance,
	caption: string,
	size: UDim2,
	position: UDim2,
	kind: string
): TextButton
	local control = Instance.new("TextButton")
	control.Size = size
	control.Position = position
	control.Text = caption
	UiStyle.Candy(control, kind)
	control.Parent = parent
	return control
end

local function button(parent: Instance, caption: string, size: UDim2, position: UDim2): TextButton
	local control = Instance.new("TextButton")
	control.Size = size
	control.Position = position
	control.Font = Enum.Font.GothamBold
	control.TextColor3 = INK
	control.TextSize = 14
	control.Text = caption
	style(control, MINT)
	control.Parent = parent
	return control
end

local function decode(value: any): { any }
	if typeof(value) == "string" then
		local ok, result = pcall(HttpService.JSONDecode, HttpService, value)
		if ok and typeof(result) == "table" then
			return result
		end
	end
	return {}
end

type StockSnapshot = { Window: number, EndsAt: number, Stock: { string } }

local function readSnapshot(): StockSnapshot?
	local raw = decode(ReplicatedStorage:GetAttribute("SnackStockSnapshotJson"))
	local window = raw.Window
	local endsAt = raw.EndsAt
	local stock = raw.Stock
	if typeof(window) ~= "number" or window % 1 ~= 0 then
		return nil
	end
	if
		typeof(endsAt) ~= "number"
		or endsAt <= 0
		or endsAt ~= endsAt
		or endsAt >= math.huge
		or endsAt <= -math.huge
	then
		return nil
	end
	if typeof(stock) ~= "table" or #stock ~= Config.SnackStandSlots then
		return nil
	end
	for index = 1, Config.SnackStandSlots do
		local id = stock[index]
		if typeof(id) ~= "string" or not SnackStandMath.GetSpecial(id) then
			return nil
		end
	end
	return { Window = window, EndsAt = endsAt, Stock = stock :: { string } }
end

local function coins(price: number): string
	local grouped = tostring(price):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return grouped .. " coins"
end

local function effect(special: typeof(Config.SnackSpecials[1])): string
	if special.Kind == "CoinTimer" then
		return string.format(
			"%ds: %dx throw coins",
			special.DurationSeconds or 0,
			special.Multiplier
		)
	elseif special.Kind == "NextPopDouble" then
		return string.format("Next POP: %dx coins", special.Multiplier)
	end
	return string.format("Next %d throws: %dx mass", special.Charges or 1, special.Multiplier)
end

local function makeStand(plot: Instance, anchor: BasePart, spawn: BasePart)
	-- The main slab ends inside the grown blob's radius. Use the spawn-side ground level instead.
	local delta = spawn.Position - anchor.Position
	local outward = Vector3.new(delta.X, 0, delta.Z).Unit
	local origin =
		Vector3.new(spawn.Position.X, spawn.Position.Y - spawn.Size.Y / 2, spawn.Position.Z)
	local base = CFrame.lookAlong(origin, outward) * CFrame.new(-9, 0, 0)
	local model = Instance.new("Model")
	model.Name = "SnackStand"

	local function part(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Size = size
		piece.CFrame = base * CFrame.new(offset)
		piece.Color = color
		piece.Material = Enum.Material.SmoothPlastic
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanTouch = false
		piece.Parent = model
		return piece
	end

	part("Counter", Vector3.new(7, 2.6, 3), Vector3.new(0, 1.3, 0), PINK)
	local top = part("Countertop", Vector3.new(7.6, 0.5, 3.5), Vector3.new(0, 2.8, 0), MINT)
	for _, x in { -3.2, 3.2 } do
		for stripe = 0, 5 do
			part(
				"Post",
				Vector3.new(0.45, 0.5, 0.45),
				Vector3.new(x, 3.25 + stripe * 0.5, 1.2),
				if stripe % 2 == 0 then CREAM else PINK
			)
		end
	end
	for stripe = -3, 3 do
		part(
			"Awning",
			Vector3.new(1.1, 0.65, 4),
			Vector3.new(stripe * 1.1, 6.2, 0),
			if stripe % 2 == 0 then PINK else CREAM
		)
	end

	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(174, 80)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 5.4, 0)
	sign.MaxDistance = 60
	sign.AlwaysOnTop = true
	sign.Parent = top
	local face = label(sign, "", UDim2.fromOffset(170, 51), UDim2.fromOffset(2, 2), 18)
	style(face, CREAM)
	face.BackgroundTransparency = 0
	label(face, "SNACK STAND", UDim2.new(1, 0, 0, 25), UDim2.fromOffset(0, 2), 18)
	local countdown = label(face, "", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 26), 15)
	local rare = label(sign, "Rare stock", UDim2.fromOffset(102, 24), UDim2.fromOffset(36, 54), 14)
	style(rare, GOLD)
	rare.TextStrokeColor3 = CREAM
	rare.TextStrokeTransparency = 0.2
	rare.BackgroundTransparency = 0
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.Rate = 9
	sparkle.Lifetime = NumberRange.new(0.5, 0.9)
	sparkle.Speed = NumberRange.new(2, 4)
	sparkle.Parent = top
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Shop"
	prompt.ObjectText = "Snack Stand"
	-- E is the POP key and F the Day 1 gift, so the shop uses R.
	prompt.KeyboardKeyCode = Enum.KeyCode.R
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.Parent = top
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 24
	click.Parent = model
	model.Parent = plot
	return model, countdown, rare, sparkle, prompt, click
end

local SnackStandUI = {}

function SnackStandUI.Init()
	-- Snacks are the only hotbar items in this game.
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	local player = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local buy = remotes:WaitForChild(RemoteNames.BuySnack) :: RemoteEvent
	local use = remotes:WaitForChild(RemoteNames.UseSnack) :: RemoteEvent
	local gui = Instance.new("ScreenGui")
	gui.Name = "SnackStandUI"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	-- The dim overlay covers the top bar strip too.
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = INK
	overlay.BackgroundTransparency = 0.5
	overlay.Active = true
	overlay.Visible = false
	overlay.Parent = gui
	-- Keep the modal below the top bar, where it sat before the overlay ignored the inset.
	local insetPadding = Instance.new("UIPadding")
	insetPadding.PaddingTop = UDim.new(0, GuiService:GetGuiInset().Y)
	insetPadding.Parent = overlay

	local modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromScale(0.92, 0.92)
	UiStyle.Card(modal)
	modal.Parent = overlay
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(360, 280)
	limit.Parent = modal
	local hide: () -> () -- defined below; the header X closes through it
	local header = UiStyle.Header(modal, "Snack Stand", "orange", function()
		hide()
	end)
	header.Position = UDim2.fromOffset(8, 8)
	header.Size = UDim2.new(1, -16, 0, Config.Ui.HeaderPx)
	local buttonPx = Config.Ui.CloseButtonPx
	local oddsToggle = candyButton(
		header,
		"?",
		UDim2.fromOffset(buttonPx, buttonPx),
		UDim2.new(1, -(2 * buttonPx + 12), 0.5, -buttonPx / 2), -- left of the header's close X
		"blue"
	)
	oddsToggle.ZIndex = 5
	local countdown = label(
		modal,
		"",
		UDim2.new(1, -24, 0, 18),
		UDim2.fromOffset(12, 8 + Config.Ui.HeaderPx + 2),
		15
	)
	countdown.TextXAlignment = Enum.TextXAlignment.Left
	countdown.TextColor3 = UiStyle.SubText

	local rows = Instance.new("ScrollingFrame")
	rows.Size = UDim2.new(1, -16, 1, -(ROWS_TOP + 6))
	rows.Position = UDim2.fromOffset(8, ROWS_TOP)
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.ScrollBarThickness = 5
	rows.ScrollBarImageColor3 = UiStyle.SubText
	rows.ScrollingDirection = Enum.ScrollingDirection.Y
	rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rows.CanvasSize = UDim2.new()
	rows.Parent = modal

	local oddsTop = 3 + Config.SnackStandSlots * 62 + 3
	local oddsRowStep = 38
	local oddsTotalY = #Config.SnackSpecials * oddsRowStep + 2
	local oddsHeight = oddsTotalY + 24
	local modalCollapsedHeight = ROWS_TOP + 6 + oddsTop + 12
	local modalExpandedHeight = ROWS_TOP + 6 + oddsTop + oddsHeight + 8
	limit.MaxSize = Vector2.new(360, modalCollapsedHeight)

	local odds = Instance.new("Frame")
	odds.Size = UDim2.new(1, -10, 0, oddsHeight)
	odds.Position = UDim2.fromOffset(3, oddsTop)
	odds.BackgroundTransparency = 1
	odds.Visible = false
	odds.Parent = rows
	local chanceTotal = 0
	for index, special in Config.SnackSpecials do
		chanceTotal += special.Chance
		local y = (index - 1) * oddsRowStep
		local entry =
			label(odds, special.Name, UDim2.new(1, -56, 0, 18), UDim2.fromOffset(0, y), 14)
		entry.TextXAlignment = Enum.TextXAlignment.Left
		local detail = label(odds, effect(special), entry.Size, UDim2.fromOffset(0, y + 18), 14)
		detail.TextXAlignment = Enum.TextXAlignment.Left
		label(odds, special.Chance .. "%", UDim2.fromOffset(48, 29), UDim2.new(1, -48, 0, y), 15)
	end
	assert(chanceTotal == 100, "Snack Stand slot chances must total 100%")
	label(
		odds,
		"Total per slot: " .. chanceTotal .. "%",
		UDim2.new(1, 0, 0, 22),
		UDim2.fromOffset(0, oddsTotalY),
		14
	)

	for _, line in odds:GetChildren() do
		if line:IsA("TextLabel") then
			line.TextColor3 = UiStyle.Text
		end
	end

	local connections: { RBXScriptConnection } = {}
	local snapshotWindow: number? = nil
	local snapshotEndsAt = 0
	local refresh: () -> ()
	local stockRows = {}
	for index = 1, Config.SnackStandSlots do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 58)
		row.Position = UDim2.fromOffset(3, 3 + (index - 1) * 62)
		style(row, UiStyle.Raised)
		row.Parent = rows
		local name = label(row, "", UDim2.new(1, -92, 0, 18), UDim2.fromOffset(8, 2), 15)
		local detail = label(row, "", name.Size, UDim2.fromOffset(8, 20), 14)
		local price = label(row, "", name.Size, UDim2.fromOffset(8, 38), 14)
		for _, item in { name, detail, price } do
			item.TextXAlignment = Enum.TextXAlignment.Left
			item.TextColor3 = UiStyle.Text
		end
		local purchaseHome = UDim2.new(1, -78, 0, 6)
		local purchase = candyButton(row, "Buy", UDim2.fromOffset(72, 42), purchaseHome, "green")
		local offer = {
			Frame = row,
			Name = name,
			Effect = detail,
			Price = price,
			Buy = purchase,
			HomePosition = purchaseHome,
			Slot = index,
			CanBuy = false,
			ShortBy = 0,
			NeedUntil = 0,
			Shaking = false,
		}
		table.insert(stockRows, offer)
		table.insert(
			connections,
			purchase.Activated:Connect(function()
				if not purchase.Interactable then
					return
				end
				if offer.CanBuy and snapshotWindow then
					buy:FireServer(snapshotWindow, offer.Slot)
				elseif offer.ShortBy > 0 then
					-- Only sound and label: the server still decides every purchase.
					SoundFx.Play("NoCoins")
					local expireAt = os.clock() + Config.Ui.NeedMoreSeconds
					offer.NeedUntil = expireAt
					refresh()
					task.delay(Config.Ui.NeedMoreSeconds, function()
						if offer.NeedUntil == expireAt then
							offer.NeedUntil = 0
						end
						if gui.Parent then
							refresh()
						end
					end)
					if not offer.Shaking and not PopImpact.ReducedMotion() then
						offer.Shaking = true
						local home = offer.HomePosition
						for _, offset in Config.Ui.ShakeOffsetsPx do
							if not gui.Parent then
								break
							end
							purchase.Position = home + UDim2.fromOffset(offset, 0)
							task.wait(Config.Ui.ShakeStepSeconds)
						end
						if gui.Parent then
							purchase.Position = home
						end
						offer.Shaking = false
					end
				end
			end)
		)
	end

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(244, 56)
	bar.BackgroundTransparency = 1
	bar.Visible = false
	bar.Parent = gui
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	barLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	barLayout.Padding = UDim.new(0, 6)
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Parent = bar
	local slots: { TextButton } = {}
	local function useSlot(index: number)
		local slot = slots[index]
		if bar.Visible and slot and slot.Visible and slot.Interactable then
			use:FireServer(index)
		end
	end
	for index = 1, Config.SnackBagMaxSlots do
		local slot = button(bar, "", UDim2.fromOffset(56, 56), UDim2.new())
		slot.LayoutOrder = index
		slot.Visible = false
		slot.TextScaled = true
		slot.TextWrapped = true
		local slotPadding = Instance.new("UIPadding")
		slotPadding.PaddingLeft = UDim.new(0, 4)
		slotPadding.PaddingRight = UDim.new(0, 4)
		slotPadding.PaddingTop = UDim.new(0, 4)
		slotPadding.PaddingBottom = UDim.new(0, 4)
		slotPadding.Parent = slot
		local slotLimit = Instance.new("UITextSizeConstraint")
		slotLimit.MinTextSize = 12
		slotLimit.MaxTextSize = 14
		slotLimit.Parent = slot
		table.insert(slots, slot)
		table.insert(
			connections,
			slot.Activated:Connect(function()
				useSlot(index)
			end)
		)
	end
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
				return
			end
			local index = table.find(SLOT_KEYS, input.KeyCode)
			if index then
				useSlot(index)
			end
		end)
	)
	local buff = label(gui, "", UDim2.fromOffset(260, 34), UDim2.new(0.5, 0, 1, -74), 14)
	buff.AnchorPoint = Vector2.new(0.5, 1)
	buff.BackgroundTransparency = 0
	buff.TextWrapped = true
	style(buff, GOLD)
	buff.Visible = false
	local function positionHotbar()
		-- Lift hotbar and active buff above THROW and JumpButton on narrow touch screens.
		if UiStyle.TouchLayout() and gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.X < 580 then
			bar.Position = UDim2.new(0.5, 0, 1, -144)
			buff.Position = UDim2.new(0.5, 0, 1, -206)
		else
			bar.Position = UDim2.new(0.5, 0, 1, -12)
			buff.Position = UDim2.new(0.5, 0, 1, -74)
		end
	end
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionHotbar))
	local toast = label(
		PopupQueue.TopBanners(),
		"Snack Stand Restocked!",
		UDim2.fromOffset(224, 34),
		UDim2.new(0.5, 0, 0, 188),
		15
	)
	toast.LayoutOrder = 33
	toast.BackgroundTransparency = 0
	toast.Active = false
	toast.ZIndex = 3
	style(toast, GOLD)
	toast.Visible = false

	local hasSnacks = false
	local function canShowSnacks(): boolean
		return not overlay.Visible and not PopupQueue.IsTopPanelOpen()
	end
	local function updateHotbarVisibility()
		local clear = canShowSnacks()
		bar.Visible = clear and hasSnacks
		if not clear then
			buff.Visible = false
		end
	end
	table.insert(connections, PopupQueue.OnTopPanelChanged(updateHotbarVisibility))
	updateHotbarVisibility()

	function hide()
		overlay.Visible = false
		for _, row in stockRows do
			row.NeedUntil = 0
		end
		updateHotbarVisibility()
		ContextActionService:UnbindAction(CLOSE_ACTION)
	end

	local function show()
		if overlay.Visible then
			return
		end
		overlay.Visible = true
		refresh()
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				hide()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	end

	table.insert(
		connections,
		oddsToggle.Activated:Connect(function()
			odds.Visible = not odds.Visible
			limit.MaxSize =
				Vector2.new(360, if odds.Visible then modalExpandedHeight else modalCollapsedHeight)
			rows.CanvasPosition = Vector2.zero
		end)
	)

	local stand: Model?
	local standClock: TextLabel?
	local standRare: TextLabel?
	local standSparkle: ParticleEmitter?
	local hasRare = false
	local standConnections: { RBXScriptConnection } = {}
	local standBlob: Instance?
	local function removeStand()
		for _, connection in standConnections do
			connection:Disconnect()
		end
		table.clear(standConnections)
		if stand then
			stand:Destroy()
		end
		stand, standClock, standRare, standSparkle, standBlob = nil, nil, nil, nil, nil
	end

	local toastUntil = 0

	local function restockingAt(now: number): boolean
		return snapshotEndsAt > 0 and now >= snapshotEndsAt
	end

	function refresh()
		local now = workspace:GetServerTimeNow()
		local clockNow = os.clock()
		local prevWindow = snapshotWindow
		local snapshot = readSnapshot()
		if snapshot then
			if snapshotWindow and snapshot.Window > snapshotWindow then
				toastUntil = now + Config.SnackStockToastSeconds
			end
			snapshotWindow = snapshot.Window
			snapshotEndsAt = snapshot.EndsAt
		else
			snapshotWindow = nil
			snapshotEndsAt = 0
		end
		if snapshotWindow ~= prevWindow then
			for _, row in stockRows do
				row.NeedUntil = 0
			end
		end
		local restocking = restockingAt(now)
		local stock = if snapshot then snapshot.Stock else {}
		local bag = decode(player:GetAttribute("SnackBagJson"))
		local foodLevel = player:GetAttribute("FoodLevel") :: number? or 1
		local boughtMask = decode(player:GetAttribute("SnackBoughtMaskJson"))
		local maskWindow = boughtMask.Window
		local maskReady = snapshotWindow ~= nil
			and typeof(maskWindow) == "number"
			and maskWindow % 1 == 0
			and maskWindow == snapshotWindow
		local mask = if maskReady and typeof(boughtMask.Mask) == "number"
			then boughtMask.Mask
			else 0
		hasRare = false
		local offers = SnackStandOffers.Build(stock, mask)
		-- Display only: the server checks coins on every buy. Unknown balance never dims.
		local leaderstats = player:FindFirstChild("leaderstats")
		local cash = leaderstats and leaderstats:FindFirstChild("Cash")
		local wallet = if cash and cash:IsA("IntValue") then cash.Value else math.huge
		odds.Position = UDim2.fromOffset(3, 6 + math.max(1, #offers) * 62)
		for index, row in stockRows do
			local offer = offers[index]
			local special = offer and SnackStandMath.GetSpecial(offer.id)
			row.Frame.Visible = offer ~= nil or (#offers == 0 and index == 1)
			row.Slot = if offer then offer.slot else index
			local bought = offer ~= nil and offer.remaining == 0
			local bagFull = #bag >= Config.SnackBagMaxSlots
			row.Name.Text = if special then special.Name else "Waiting for stock"
			row.Effect.Text = if special then effect(special) else ""
			local price = if special then SnackStandMath.Price(special.Id, foodLevel) else 0
			row.Price.Text = if special
				then coins(price) .. SnackStandOffers.LeftNote(offer)
				else ""
			local ready = special ~= nil
				and not bought
				and not bagFull
				and not restocking
				and maskReady
			local affordable = price <= wallet
			local shortBy = if ready and not affordable then price - wallet else 0
			local showNeed = shortBy > 0 and clockNow < row.NeedUntil
			row.CanBuy = ready and affordable
			row.ShortBy = shortBy
			row.Buy.Visible = special ~= nil
			row.Buy.Text =
				SnackStandOffers.BuyCaption(offer, bagFull, if showNeed then shortBy else nil)
			row.Buy.Interactable = ready
			UiStyle.SetKind(row.Buy, if row.CanBuy then "green" else "grey")
			hasRare = hasRare or (special ~= nil and special.Chance <= 12)
		end
		hasSnacks = false
		for index, slot in slots do
			local entry = bag[index]
			local special = entry and SnackStandMath.GetSpecial(entry.Id)
			slot.Visible = special ~= nil
			slot.Text = if special then special.Name else ""
			slot.Interactable = special ~= nil
			hasSnacks = hasSnacks or special ~= nil
			slot.BackgroundColor3 = MINT
		end
		updateHotbarVisibility()
	end

	for _, attribute in { "SnackBagJson", "SnackBoughtMaskJson", "FoodLevel" } do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	-- Buy sound: plays only once the server has added the slot to the bought mask.
	local function readMask(): (number?, number?)
		local raw = decode(player:GetAttribute("SnackBoughtMaskJson"))
		local window, mask = raw.Window, raw.Mask
		return if typeof(window) == "number" then window else nil,
			if typeof(mask) == "number" then mask else nil
	end
	local lastWindow, lastMask = readMask()
	table.insert(
		connections,
		player:GetAttributeChangedSignal("SnackBoughtMaskJson"):Connect(function()
			local window, mask = readMask()
			if SnackStandOffers.JustBought(lastWindow, lastMask, window, mask) then
				SoundFx.Play("SnackBuy")
			end
			lastWindow, lastMask = window, mask
		end)
	)
	table.insert(
		connections,
		ReplicatedStorage:GetAttributeChangedSignal("SnackStockSnapshotJson"):Connect(refresh)
	)

	local nextPlotCheck = 0
	local lastSecond = -1
	local lastRestocking = false
	local lastUses, lastSoda = -1, -1
	local lastId: string?
	local lastPop: boolean?
	local function update()
		local now = workspace:GetServerTimeNow()
		if now >= nextPlotCheck then
			nextPlotCheck = now + 0.25
			if
				stand
				and (
					not stand:IsDescendantOf(workspace)
					or not standBlob
					or standBlob.Parent ~= stand.Parent
				)
			then
				removeStand()
				hide()
			end
			if not stand then
				for _, plot in CollectionService:GetTagged("Plot") do
					local blob = plot:FindFirstChild("Blob")
					local anchor = plot:FindFirstChild("BlobAnchor")
					local spawn = plot:FindFirstChild("PlotSpawn")
					if
						blob
						and blob:GetAttribute("OwnerUserId") == player.UserId
						and anchor
						and anchor:IsA("BasePart")
						and spawn
						and spawn:IsA("BasePart")
						and plot:IsDescendantOf(workspace)
					then
						local model, clock, rare, sparkle, prompt, click =
							makeStand(plot, anchor, spawn)
						stand, standClock, standRare, standSparkle, standBlob =
							model, clock, rare, sparkle, blob
						table.insert(standConnections, prompt.Triggered:Connect(show))
						table.insert(standConnections, click.MouseClick:Connect(show))
						lastSecond = -1
						break
					end
				end
			end
			if standRare and standSparkle then
				standRare.Visible = hasRare
				standSparkle.Enabled = hasRare
			end
		end

		local seconds = if snapshotEndsAt > 0
			then math.max(0, math.ceil(snapshotEndsAt - now))
			else -2
		local restocking = restockingAt(now)
		if seconds ~= lastSecond or restocking ~= lastRestocking then
			local wasRestocking = lastRestocking
			lastSecond = seconds
			lastRestocking = restocking
			local caption = if restocking
				then "Restocking..."
				elseif seconds >= 0 then string.format(
					"Restock %d:%02d",
					seconds // 60,
					seconds % 60
				)
				else ""
			countdown.Text = caption
			if standClock then
				standClock.Text = caption
			end
			if restocking ~= wasRestocking then
				refresh()
			end
		end
		toast.Visible = now < toastUntil

		local uses = player:GetAttribute("ActiveSnackUses") :: number? or 0
		local id = player:GetAttribute("ActiveSnackId") :: string? or ""
		local sodaEnd = player:GetAttribute("FizzySodaEndsAt") :: number? or 0
		local soda = math.max(0, math.ceil(sodaEnd - now))
		local pop = player:GetAttribute("NextPopDouble") == true
		if uses ~= lastUses or id ~= lastId or soda ~= lastSoda or pop ~= lastPop then
			lastUses, lastId, lastSoda, lastPop = uses, id, soda, pop
			local captions = {}
			local special = SnackStandMath.GetSpecial(id)
			if uses > 0 and special then
				table.insert(captions, string.format("%s: %d left", special.Name, uses))
			end
			if soda > 0 then
				table.insert(captions, string.format("Fizzy Soda: %ds", soda))
			end
			if pop then
				table.insert(captions, "Star Sprinkles: 2x next POP")
			end
			buff.Text = table.concat(captions, "\n")
			buff.Size = UDim2.fromOffset(260, 12 + math.max(1, #captions) * 16)
		end
		buff.Visible = buff.Text ~= "" and canShowSnacks()
	end

	table.insert(
		connections,
		gui.Destroying:Connect(function()
			ContextActionService:UnbindAction(CLOSE_ACTION)
			for _, connection in connections do
				connection:Disconnect()
			end
			removeStand()
			toast:Destroy()
		end)
	)
	gui.Parent = player:WaitForChild("PlayerGui")
	positionHotbar()
	refresh()
	update()
	table.insert(connections, RunService.Heartbeat:Connect(update))
	task.spawn(function()
		local cash = player:WaitForChild("leaderstats"):WaitForChild("Cash")
		-- Destroyed while waiting: its connections were already cleaned up.
		if gui.Parent then
			table.insert(connections, cash.Changed:Connect(refresh))
			refresh()
		end
	end)
end

return SnackStandUI
