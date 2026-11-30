--!strict

local Startup = require(script.Parent.Startup)

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SoundFx = require(script.Parent.SoundFx)
local player = Players.LocalPlayer
local UpgradeUI = {}

function UpgradeUI.Init()
	local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "UpgradeUI"), "BlobHUD", "UpgradeUI")
	if not gui or not gui:IsA("ScreenGui") then
		return
	end
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "UpgradeUI")
	if not remotes then
		return
	end
	local idleColor = Color3.fromRGB(56, 44, 87)
	local affordableColor = Color3.fromRGB(95, 42, 165)
	local toggle = Instance.new("TextButton")
	toggle.AnchorPoint = Vector2.new(0.5, 0)
	-- Leave room for Codes and keep the affordability pulse clear of its neighbors.
	toggle.Position = UDim2.new(0.5, -25, 0, 48)
	toggle.Size = UDim2.fromOffset(110, 44)
	toggle.BackgroundColor3 = idleColor
	toggle.TextColor3 = Color3.new(1, 1, 1)
	toggle.Font = Enum.Font.GothamBold
	toggle.TextSize = 16
	toggle.Text = "Upgrades"
	toggle.Parent = gui
	local toggleScale = Instance.new("UIScale")
	toggleScale.Archivable = false
	toggleScale.Parent = toggle
	local pulse = TweenService:Create(
		toggleScale,
		TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
		{ Scale = 1.12 }
	)

	local panel = Instance.new("Frame")
	panel.Name = "UpgradesPanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	local function positionPanel()
		-- Use the snack hotbar's slot while PopupQueue has it hidden.
		local bottom = if UserInputService.TouchEnabled and gui.AbsoluteSize.X < 580
			then -144
			else -12
		panel.Position = UDim2.new(0.5, 0, 1, bottom)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionPanel)
	positionPanel()
	panel.Size = UDim2.new(0.9, 0, 0, 48)
	panel.BackgroundTransparency = 1
	panel.ZIndex = 2
	panel.Visible = false
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(264, 48)
	limit.Parent = panel
	local affordableTracks: { [string]: boolean } = {}
	local wasAffordable = false
	local function refreshToggle()
		local anyAffordable = affordableTracks.Food == true or affordableTracks.Arm == true
		local showCue = not panel.Visible and anyAffordable
		toggle.Text = if panel.Visible then "Close" elseif showCue then "Upgrades!" else "Upgrades"
		toggle.BackgroundColor3 = if showCue then affordableColor else idleColor
		if anyAffordable and not wasAffordable and not panel.Visible then
			pulse:Cancel()
			toggleScale.Scale = 1
			pulse:Play()
		end
		wasAffordable = anyAffordable
	end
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

	toggle.Activated:Connect(function()
		local opening = not panel.Visible
		if opening then
			for _, sibling in gui:GetChildren() do
				if sibling:IsA("ScrollingFrame") then
					sibling.Visible = false
				end
			end
		end
		panel.Visible = opening
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		refreshToggle()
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

	task.spawn(function()
		local cash =
			Startup.Wait(Startup.Wait(player, "leaderstats", "UpgradeUI"), "Cash", "UpgradeUI")
		if not cash or not cash:IsA("IntValue") then
			return
		end
		for index, track in { "Food", "Arm" } do
			local attribute = track .. "Level"
			local remoteName = if track == "Food" then RemoteNames.BuyFood else RemoteNames.BuyArm
			local remote = Startup.Wait(remotes, remoteName, "UpgradeUI")
			if not remote or not remote:IsA("RemoteEvent") then
				continue
			end
			local button = toggle:Clone()
			button.AnchorPoint = Vector2.new(0.5, 0.5)
			button.Position = UDim2.fromScale(index * 0.5 - 0.25, 0.5)
			button.Size = UDim2.fromScale(0.48, 1)
			button.TextWrapped = true
			button.TextScaled = true
			local textSizeConstraint = Instance.new("UITextSizeConstraint")
			textSizeConstraint.MaxTextSize = 14
			textSizeConstraint.Parent = button
			button.ZIndex = 2
			button.Parent = panel
			local scale = Instance.new("UIScale")
			scale.Parent = button
			local affordable = false
			local isMaxed = false
			local function refresh()
				local nextLevel = (player:GetAttribute(attribute) :: number? or 1) + 1
				local food = Config.Foods[nextLevel]
				local cost = if track == "Food"
					then food and food.Cost
					else Config.ArmCosts[nextLevel]
				local name = if track == "Food" and food then food.Id else "Arm " .. nextLevel
				affordable = cost ~= nil and cash.Value >= cost
				isMaxed = cost == nil
				if cost then
					local digits = string.format("%.0f", cost)
					local formattedCost =
						digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(-?),", "%1")
					button.Text = name .. "\n" .. formattedCost .. " coins"
				else
					button.Text = track .. " maxed"
				end
				button.BackgroundColor3 = if affordable then affordableColor else idleColor
				affordableTracks[track] = affordable
				refreshToggle()
			end
			local release = TweenService:Create(
				scale,
				TweenInfo.new(0.16, Enum.EasingStyle.Back),
				{ Scale = 1 }
			)
			local lastRequest = -math.huge
			button.Activated:Connect(function()
				release:Cancel()
				scale.Scale = 0.87
				release:Play()
				if affordable and os.clock() - lastRequest >= 0.5 then
					lastRequest = os.clock()
					remote:FireServer()
				elseif not affordable and not isMaxed then
					-- Only a sound: the server still decides every purchase.
					SoundFx.Play("NoCoins")
				end
			end)
			cash.Changed:Connect(refresh)
			player:GetAttributeChangedSignal(attribute):Connect(refresh)
			refresh()
		end
	end)
end

return table.freeze(UpgradeUI)
