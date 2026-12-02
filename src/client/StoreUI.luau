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

local Config = require(ReplicatedStorage.Shared.Config)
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

-- kind: candy colour of the top toggle and the card's title strip. label: toggle text while
-- closed (defaults to name).
function StoreUI.CreatePanel(
	name: string,
	offset: number,
	width: number,
	kind: string,
	label: string?
): (ScrollingFrame?, TextButton?)
	local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "StoreUI"), "BlobHUD", "StoreUI")
	if not gui or not gui:IsA("ScreenGui") then
		return nil, nil
	end
	local toggle = StoreUI.AddButton(gui, label or name, kind)
	toggle.AnchorPoint = Vector2.new(0.5, 0)
	toggle.Position = UDim2.new(0.5, offset, 0, 42)
	toggle.Size = UDim2.fromOffset(width, 44)
	UiStyle.DockTouchAction(gui, toggle, offset, width)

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
	panel.Visible = false
	panel.ZIndex = 3
	panel.Parent = gui

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(300, 300)
	if UserInputService.TouchEnabled then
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
	local popScale = Instance.new("UIScale")
	popScale.Parent = panel
	local closing: Tween? = nil
	local function setOpen(open: boolean)
		if closing then
			closing:Cancel()
			closing = nil
		end
		SoundFx.Play("Click", nil, nil, if open then 1 else Config.Ui.PanelCloseSpeed, true)
		if PopImpact.ReducedMotion() then
			popScale.Scale = 1
			panel.Visible = open
		elseif open then
			popScale.Scale = Config.Ui.PanelStartScale
			panel.Visible = true
			TweenService:Create(
				popScale,
				TweenInfo.new(
					Config.Ui.PanelPopSeconds,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out
				),
				{ Scale = 1 }
			):Play()
		else
			local tween = TweenService:Create(
				popScale,
				TweenInfo.new(
					Config.Ui.PanelCloseSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In
				),
				{ Scale = Config.Ui.PanelStartScale }
			)
			closing = tween
			tween.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed then
					closing = nil
					panel.Visible = false
					popScale.Scale = 1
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
		if
			selected
			and (selected == toggle or selected == panel or selected:IsDescendantOf(panel))
			and toggle.Visible
			and toggle.Selectable
			and toggle.Parent ~= nil
			and gui.Enabled
		then
			GuiService.SelectedObject = toggle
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

function StoreUI.Init()
	local passes = PurchaseConfig.Passes
	local products = PurchaseConfig.Products
	if
		passes.DoubleCoins == 0
		and passes.AutoThrower == 0
		and products.SnackStorm == 0
		and products.CoinPile == 0
	then
		return
	end
	local panel = StoreUI.CreatePanel("Store", -132, 80, "gold")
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

	-- Prompt result card. Cosmetic only: Purchases.luau grants on the server.
	local result = Instance.new("TextLabel")
	result.Name = "PurchaseResult"
	result.Size = UDim2.new(1, 0, 0, 56)
	result.Font = UiStyle.Font
	result.TextSize = 18
	result.TextWrapped = true
	result.TextColor3 = UiStyle.Ink
	result.LayoutOrder = 0 -- right under the header, so it is seen without scrolling
	result.ZIndex = 3
	result.Visible = false
	result.Parent = panel
	UiStyle.Card(result)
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
