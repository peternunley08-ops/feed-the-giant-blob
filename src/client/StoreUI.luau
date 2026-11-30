--!strict

local Startup = require(script.Parent.Startup)

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local player = Players.LocalPlayer
local StoreUI = {}

function StoreUI.AddButton(parent: Instance, label: string): TextButton
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, 0, 0, 40)
	button.BackgroundColor3 = Color3.fromRGB(56, 44, 87)
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.Text = label
	button.Parent = parent
	return button
end

function StoreUI.CreatePanel(name: string, position: number | Frame): ScrollingFrame?
	local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "StoreUI"), "BlobHUD", "StoreUI")
	if not gui or not gui:IsA("ScreenGui") then
		return nil
	end
	local toggle = StoreUI.AddButton(if typeof(position) == "number" then gui else position, name)
	if typeof(position) == "number" then
		toggle.AnchorPoint = Vector2.new(0.5, 0)
		toggle.Position = UDim2.new(0.5, position, 0, 48)
	else
		toggle.LayoutOrder = 8
	end
	toggle.Size = UDim2.fromOffset(88, 32)

	local panel = Instance.new("ScrollingFrame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 86)
	panel.Size = UDim2.new(0.9, 0, 0.68, -86)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.CanvasSize = UDim2.fromOffset(0, 0)
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.ScrollingDirection = Enum.ScrollingDirection.Y
	panel.ScrollBarThickness = 4
	panel.Visible = false
	panel.ZIndex = 3
	panel.Parent = gui

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(300, 264)
	limit.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local closeActionName = "BlobHUD_Close_" .. panel.Name
	local function closeOnButtonB(
		_: string,
		inputState: Enum.UserInputState
	): Enum.ContextActionResult
		if
			inputState ~= Enum.UserInputState.Begin
			or not panel.Visible
			or not gui.Enabled
			or GuiService.MenuIsOpen
			or UserInputService:GetFocusedTextBox()
		then
			return Enum.ContextActionResult.Pass
		end

		local selected = GuiService.SelectedObject
		panel.Visible = false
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
		toggle.Text = if panel.Visible then "Close" else name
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
		local opening = not panel.Visible
		if opening then
			for _, sibling in gui:GetChildren() do
				if
					sibling:IsA("ScrollingFrame")
					or (sibling:IsA("GuiObject") and sibling.Name == "UpgradesPanel")
				then
					sibling.Visible = false
				end
			end
		end
		panel.Visible = opening
	end)
	return panel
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
	local panel = StoreUI.CreatePanel("Store", -105)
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
			local button = StoreUI.AddButton(panel, offer.name)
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
