--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)

local CodesUI = {}
local MESSAGES: { [string]: string } = {
	ok = "Code redeemed! Enjoy your reward.",
	invalid = "Couldn't redeem that code. Check it and try again.",
	used = "You've already redeemed this code.",
	["rate-limited"] = "Give it a moment, then try again.",
}

function CodesUI.Init(gui: ScreenGui)
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "CodesUI")
	local remote = Startup.Wait(remotes, RemoteNames.RedeemCode, "CodesUI")
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	-- Offset 131 keeps the Codes toggle clear of Blob-dex on a 360 px phone (both use 44 px height).
	local panel, toggle = StoreUI.CreatePanel("Codes", 131, 50)
	if not panel or not toggle then
		return
	end
	panel.Size = UDim2.new(0.9, 0, 1, -100)
	panel.Selectable = false

	local input = Instance.new("TextBox")
	input.Name = "Code"
	input.Size = UDim2.new(1, 0, 0, 40)
	input.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
	input.TextColor3 = Color3.new(1, 1, 1)
	input.PlaceholderColor3 = Color3.fromRGB(210, 210, 220)
	input.Font = Enum.Font.GothamBold
	input.TextSize = 16
	input.PlaceholderText = "Enter a code"
	input.Text = ""
	input.ClearTextOnFocus = false
	input.Selectable = true
	input.LayoutOrder = 1
	input.ZIndex = 4
	input.Parent = panel
	panel.BackgroundColor3 = input.BackgroundColor3
	panel.BackgroundTransparency = 0

	local redeem = StoreUI.AddButton(panel, "Redeem")
	redeem.LayoutOrder = 2
	redeem.ZIndex = 4
	local close = StoreUI.AddButton(panel, "Close")
	close.LayoutOrder = 3
	close.ZIndex = 4

	local toast = Instance.new("TextLabel")
	toast.Name = "RedeemToast"
	toast.Size = UDim2.new(1, 0, 0, 60)
	toast.BackgroundColor3 = input.BackgroundColor3
	toast.TextColor3 = input.TextColor3
	toast.Font = input.Font
	toast.TextSize = 14
	toast.TextWrapped = true
	toast.LayoutOrder = 4
	toast.ZIndex = 4
	toast.Visible = false
	toast.Parent = panel

	local function submit()
		-- Send at most one byte over the limit so the server can reject oversized input.
		remote:FireServer(input.Text:sub(1, Config.RedeemCodeMaxLength + 1))
	end
	redeem.Activated:Connect(submit)
	input.FocusLost:Connect(function(enterPressed)
		if enterPressed and panel.Visible then
			submit()
		end
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)

	local playerGui = gui.Parent :: PlayerGui
	local hudDisplayOrder = gui.DisplayOrder
	local openedWithGamepad = false
	playerGui.ChildAdded:Connect(function(child)
		if panel.Visible and child.Name == "BoostsHUD" and child:IsA("ScreenGui") then
			child.Enabled = false
		end
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		local open = panel.Visible
		gui.DisplayOrder = if open then 11 else hudDisplayOrder
		local boosts = playerGui:FindFirstChild("BoostsHUD")
		if boosts and boosts:IsA("ScreenGui") then
			boosts.Enabled = not open
		end

		local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		if open then
			openedWithGamepad = gamepad
			if gamepad then
				GuiService.SelectedObject = input
			end
		else
			input:ReleaseFocus()
			if gamepad or openedWithGamepad then
				GuiService.SelectedObject = toggle
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(key)
		-- A focused TextBox can consume B before the shared close action sees it.
		if
			key.KeyCode == Enum.KeyCode.ButtonB
			and panel.Visible
			and gui.Enabled
			and input:IsFocused()
			and not GuiService.MenuIsOpen
		then
			panel.Visible = false
		end
	end)

	local toastId = 0
	remote.OnClientEvent:Connect(function(status: string)
		local message = MESSAGES[status]
		if not message then
			return
		end
		toastId += 1
		local id = toastId
		toast.Text = message
		toast.Visible = true
		task.delay(Config.RedeemCodeToastSeconds, function()
			if id == toastId then
				toast.Visible = false
			end
		end)
	end)
end

return table.freeze(CodesUI)
