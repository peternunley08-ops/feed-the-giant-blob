--!strict

local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local player = Players.LocalPlayer
local StoreUI = {}

function StoreUI.AddButton(parent: Instance, label: string, kind: string?): TextButton
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, 0, 0, 44)
	button.Text = label
	UiStyle.Candy(button, kind or "purple")
	button.Parent = parent
	return button
end

-- name: panel name and its Config.Ui.Dock id. kind: candy colour of the dock toggle and the
-- card's title strip. label: toggle text while closed (defaults to name).
function StoreUI.CreatePanel(
	name: string,
	kind: string,
	label: string?
): (ScrollingFrame?, TextButton?)
	local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "StoreUI"), "BlobHUD", "StoreUI")
	if not gui or not gui:IsA("ScreenGui") then
		return nil, nil
	end
	local toggle = StoreUI.AddButton(gui, label or name, kind)
	UiStyle.DockMenu(gui, toggle, name, kind)

	local panel = Instance.new("ScrollingFrame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 90)
	panel.Size = UDim2.new(0.9, 0, 0.68, -86)
	panel.BorderSizePixel = 0
	panel.CanvasSize = UDim2.fromOffset(0, 0)
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.ScrollingDirection = Enum.ScrollingDirection.Y
	panel.ScrollBarThickness = 4
	panel.ScrollBarImageColor3 = UiStyle.SubText
	panel.Visible = false
	panel.ZIndex = 3
	panel.Parent = gui
	UiStyle.RegisterPanel(gui, panel)

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(300, 300)
	if UiStyle.TouchLayout() then
		UiStyle.FitTouchPanel(panel)
	end
	limit.Parent = panel
	UiStyle.Card(panel)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, Config.Ui.CardPadPx)
	pad.PaddingBottom = UDim.new(0, Config.Ui.CardPadPx)
	pad.PaddingLeft = UDim.new(0, Config.Ui.CardPadPx)
	pad.PaddingRight = UDim.new(0, 12) -- clear of the scroll bar
	pad.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel
	-- Pop in / shrink out. Opening another panel still hides this one instantly and silently.
	-- One UIScale per panel: RegisterPanel's PC size, which the pop scales around.
	local popScale = panel:FindFirstChild("PanelScale") :: UIScale
	local closing: Tween? = nil
	local function setOpen(open: boolean)
		if closing then
			closing:Cancel()
			closing = nil
		end
		SoundFx.Play("Click", nil, nil, if open then 1 else Config.Ui.PanelCloseSpeed, true)
		local fit = UiStyle.PanelScale(panel) -- read before the pop changes Scale
		if PopImpact.ReducedMotion() then
			popScale.Scale = fit
			panel.Visible = open
		elseif open then
			popScale.Scale = Config.Ui.PanelStartScale * fit
			panel.Visible = true
			TweenService:Create(
				popScale,
				TweenInfo.new(
					Config.Ui.PanelPopSeconds,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out
				),
				{ Scale = fit }
			):Play()
		else
			local tween = TweenService:Create(
				popScale,
				TweenInfo.new(
					Config.Ui.PanelCloseSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In
				),
				{ Scale = Config.Ui.PanelStartScale * fit }
			)
			closing = tween
			tween.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed then
					closing = nil
					panel.Visible = false
					popScale.Scale = fit
				end
			end)
			tween:Play()
		end
	end

	local header = UiStyle.Header(panel, name, kind, function()
		setOpen(false)
	end)
	header.LayoutOrder = -1
	-- These buttons play their own open/close click, so SoundFx's generic click skips them.
	toggle:SetAttribute("PanelSound", true)
	local headerClose = header:FindFirstChild("Close")
	if headerClose then
		headerClose:SetAttribute("PanelSound", true)
	end

	local closeActionName = "BlobHUD_Close_" .. panel.Name
	local function closeOnButtonB(
		_: string,
		inputState: Enum.UserInputState
	): Enum.ContextActionResult
		local focused = UserInputService:GetFocusedTextBox()
		if
			inputState ~= Enum.UserInputState.Begin
			or not panel.Visible
			or not gui.Enabled
			or GuiService.MenuIsOpen
			or (focused and not focused:IsDescendantOf(panel))
		then
			return Enum.ContextActionResult.Pass
		end

		local selected = GuiService.SelectedObject
		setOpen(false)
		local focusTarget = UiStyle.FocusDockToggle(gui, toggle)
		if
			selected
			and (selected == toggle or selected == panel or selected:IsDescendantOf(panel))
			and focusTarget.Visible
			and focusTarget.Selectable
			and focusTarget.Parent ~= nil
			and gui.Enabled
		then
			GuiService.SelectedObject = focusTarget
		end
		return Enum.ContextActionResult.Sink
	end
	local function unbindCloseAction()
		ContextActionService:UnbindAction(closeActionName)
	end
	panel.Destroying:Connect(unbindCloseAction)

	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		toggle.Text = if panel.Visible then "Close" else label or name
		if panel.Visible then
			ContextActionService:BindActionAtPriority(
				closeActionName,
				closeOnButtonB,
				false,
				Enum.ContextActionPriority.High.Value,
				Enum.KeyCode.ButtonB
			)
		else
			unbindCloseAction()
		end
	end)
	toggle.Activated:Connect(function()
		local opening = not panel.Visible or closing ~= nil
		if opening then
			for _, sibling in gui:GetChildren() do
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
		end
		setOpen(opening)
	end)
	return panel, toggle
end

type Pack = { Id: number, Name: string, Seconds: number, Robux: number, Tag: string? }

local function packLabel(
	parent: Instance,
	height: number,
	maxSize: number,
	order: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, height)
	label.Font = UiStyle.Font
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = UiStyle.Ink
	label.TextStrokeTransparency = 0
	label.LayoutOrder = order
	label.ZIndex = 4
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	label.Parent = parent
	return label
end

-- A row of coin pack tiles. The coin amount is display only: Shop.luau works out the real
-- grant on the server from the saved tier and levels when the receipt arrives.
local function buildCoinPacks(panel: ScrollingFrame, packs: { Pack }, order: number)
	local heading = packLabel(panel, 22, 18, order)
	heading.Text = "Coin Packs"
	heading.TextColor3 = UiStyle.Text
	heading.TextStrokeTransparency = 1
	heading.ZIndex = 3

	local row = Instance.new("Frame")
	row.Name = "CoinPacks"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 100)
	row.LayoutOrder = order + 1
	row.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	local coinLabels: { [TextLabel]: number } = {}
	for index, pack in packs do
		local tile = Instance.new("TextButton")
		tile.Name = pack.Name
		tile.Text = ""
		tile.Size = UDim2.new(1 / 3, -4, 1, 0)
		tile.LayoutOrder = index
		UiStyle.Candy(tile, "green")
		tile.ZIndex = 3
		tile.Parent = row
		local stack = Instance.new("UIListLayout")
		stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
		stack.VerticalAlignment = Enum.VerticalAlignment.Center
		stack.SortOrder = Enum.SortOrder.LayoutOrder
		stack.Parent = tile
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 4)
		pad.PaddingRight = UDim.new(0, 4)
		pad.Parent = tile

		packLabel(tile, 14, 12, 1).Text = pack.Tag or ""
		packLabel(tile, 22, 16, 2).Text = pack.Name
		coinLabels[packLabel(tile, 26, 20, 3)] = pack.Seconds
		local price = packLabel(tile, 20, 16, 4)
		price.Text = "R$ " .. pack.Robux
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(pack.Id, Enum.InfoType.Product)
			end)
			if ok and typeof(info) == "table" and typeof(info.PriceInRobux) == "number" then
				price.Text = "R$ " .. info.PriceInRobux
			end
		end)
		tile.Activated:Connect(function()
			MarketplaceService:PromptProductPurchase(player, pack.Id)
		end)
	end

	local function level(name: string): number
		local value = player:GetAttribute(name)
		return if typeof(value) == "number" then value else 1
	end
	local function refresh()
		for label, seconds in coinLabels do
			local coins = BlobMath.CoinPileAmount(
				level("Tier"),
				level("FoodLevel"),
				level("ArmLevel"),
				seconds
			)
			label.Text = "\u{1FA99} " .. MegaPopMath.Commas(coins)
		end
	end
	for _, attribute in { "Tier", "FoodLevel", "ArmLevel" } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	refresh()
end

function StoreUI.Init()
	local passes = PurchaseConfig.Passes
	local products = PurchaseConfig.Products
	local packs: { Pack } = {}
	for _, pack in Config.CoinPacks do
		local id = (PurchaseConfig.CoinPacks :: any)[pack.Key] :: number
		if id ~= 0 then
			table.insert(packs, {
				Id = id,
				Name = pack.Name,
				Seconds = pack.Seconds,
				Robux = pack.Robux,
				Tag = (pack :: any).Tag,
			})
		end
	end
	if
		passes.DoubleCoins == 0
		and passes.AutoThrower == 0
		and products.SnackStorm == 0
		and products.CoinPile == 0
		and #packs == 0
	then
		return
	end
	local panel = StoreUI.CreatePanel("Store", "gold")
	if not panel then
		return
	end
	-- Keep gamepad B from being eaten by ScrollingFrame back-navigation.
	panel.Selectable = false
	for index, offer in
		{
			{ name = "2x Coins", id = passes.DoubleCoins, pass = true },
			{ name = "Auto-Thrower", id = passes.AutoThrower, pass = true },
			{ name = "Snack Storm", id = products.SnackStorm, pass = false },
			{ name = "Coin Pile", id = products.CoinPile, pass = false },
		}
	do
		if offer.id ~= 0 then
			local button = StoreUI.AddButton(panel, offer.name, "green")
			button.LayoutOrder = index
			button.ZIndex = 3
			button.Activated:Connect(function()
				if offer.pass then
					MarketplaceService:PromptGamePassPurchase(player, offer.id)
				else
					MarketplaceService:PromptProductPurchase(player, offer.id)
				end
			end)
		end
	end
	if #packs > 0 then
		buildCoinPacks(panel, packs, 7)
	end

	-- Prompt result card. Cosmetic only: Purchases.luau grants on the server.
	local result = Instance.new("TextLabel")
	result.Name = "PurchaseResult"
	result.Size = UDim2.new(1, 0, 0, 56)
	result.Font = UiStyle.Font
	result.TextSize = 18
	result.TextWrapped = true
	result.TextColor3 = UiStyle.Text
	result.LayoutOrder = 0 -- right under the header, so it is seen without scrolling
	result.ZIndex = 3
	result.Visible = false
	result.Parent = panel
	UiStyle.Slab(result)
	local resultScale = Instance.new("UIScale")
	resultScale.Parent = result
	local resultId = 0
	local function showResult(purchased: boolean)
		resultId += 1
		local id = resultId
		result.Text = if purchased
			then "Thank you! Enjoy your goodies!"
			else "No worries \u{2014} nothing was charged."
		result.Visible = true
		if purchased then
			SoundFx.Play("TierFanfare")
		end
		if PopImpact.ReducedMotion() then
			resultScale.Scale = 1
		else
			resultScale.Scale = Config.Ui.PanelStartScale
			TweenService:Create(
				resultScale,
				TweenInfo.new(
					Config.Ui.PanelPopSeconds,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out
				),
				{ Scale = 1 }
			):Play()
		end
		task.delay(Config.StoreResultSeconds, function()
			if id == resultId then
				result.Visible = false
			end
		end)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(buyer, _, purchased)
		if buyer == player then
			showResult(purchased)
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _, purchased)
		if userId == player.UserId then
			showResult(purchased)
		end
	end)

	if passes.AutoThrower == 0 then
		return
	end

	local remote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "StoreUI"),
		RemoteNames.SetAutoThrow,
		"StoreUI"
	)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	local toggle = StoreUI.AddButton(panel, "")
	toggle.LayoutOrder = 5
	toggle.ZIndex = 3
	toggle.Visible = false
	local hint = packLabel(panel, 34, 14, 6)
	hint.Text =
		"Feeds your Blob for you while you stand on your plot. Hold the mouse to feed by hand."
	hint.TextWrapped = true
	hint.Visible = false
	toggle:GetPropertyChangedSignal("Visible"):Connect(function()
		hint.Visible = toggle.Visible
	end)
	local function refresh()
		toggle.Text = if player:GetAttribute("AutoThrow") == true
			then "Auto-Thrower: On"
			else "Auto-Thrower: Off"
	end
	player:GetAttributeChangedSignal("AutoThrow"):Connect(refresh)
	refresh()

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(buyer, id, purchased)
		if buyer == player and id == passes.AutoThrower and purchased then
			toggle.Visible = true
		end
	end)
	task.spawn(function()
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passes.AutoThrower)
		end)
		if not ok or owns then
			toggle.Visible = true
		end
	end)

	local lastRequest = -math.huge
	toggle.Activated:Connect(function()
		if os.clock() - lastRequest >= 1 then
			lastRequest = os.clock()
			remote:FireServer(player:GetAttribute("AutoThrow") ~= true)
		end
	end)
end

return table.freeze(StoreUI)
