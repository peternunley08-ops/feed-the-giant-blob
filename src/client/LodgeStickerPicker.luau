--!strict
-- Lodge guestbook sticker picker (issue #236): preset stickers only, no typed text.
-- Mouse, touch and gamepad: the first sticker gets selection focus, ButtonB or Close shuts it.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local CFG = Config.Season.Lodge
local SHADOW = Color3.fromRGB(28, 42, 82)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local CLOSE_ACTION = "LodgeStickerPickerClose"
local DISPLAY_ORDER = 12 -- same as SnackStandUI: player-opened panels sit above PopupQueue cards

local LodgeStickerPicker = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(btn: TextButton)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize, tc.MinTextSize, tc.Parent = 22, 12, btn
end

-- Returns open(onPick), close(), destroy().
function LodgeStickerPicker.new(): (((number) -> ()) -> (), () -> (), () -> ())
	local screen: ScreenGui? = nil
	local firstButton: TextButton? = nil
	local onPick: ((number) -> ())? = nil
	local openToken = 0

	local function close()
		openToken += 1
		ContextActionService:UnbindAction(CLOSE_ACTION)
		local gui = screen
		if not gui then
			return
		end
		gui.Enabled = false
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end

	local function buildGui(): ScreenGui
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled =
			"LodgeStickerPicker", false, true, false
		gui.DisplayOrder = DISPLAY_ORDER
		local backdrop = Instance.new("TextButton")
		backdrop.Size, backdrop.BackgroundColor3, backdrop.BackgroundTransparency =
			UDim2.fromScale(1, 1), SHADOW, 0.55
		backdrop.AutoButtonColor, backdrop.Text, backdrop.Selectable = false, "", false
		backdrop.Activated:Connect(close)
		backdrop.Parent = gui

		local panel = Instance.new("Frame")
		panel.AnchorPoint, panel.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		panel.Size, panel.BackgroundColor3 = UDim2.fromScale(0.9, 0.6), SHADOW
		panel.Active = true -- taps between buttons must not fall through to the backdrop
		corner(panel, 18)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize, limit.Parent = Vector2.new(460, 350), panel
		panel.Parent = backdrop

		local title = Instance.new("TextLabel")
		title.Size, title.BackgroundTransparency = UDim2.fromScale(1, 0.18), 1
		title.Font, title.Text, title.TextScaled, title.TextColor3 =
			Enum.Font.FredokaOne, "Stamp a Guestbook Sticker!", true, WARM_GLOW
		title.Parent = panel

		local gridHolder = Instance.new("Frame")
		gridHolder.Position, gridHolder.Size = UDim2.new(0, 12, 0.2, 0), UDim2.new(1, -24, 0.6, -6)
		gridHolder.BackgroundTransparency, gridHolder.Parent = 1, panel
		local grid = Instance.new("UIGridLayout")
		grid.CellSize, grid.CellPadding = UDim2.new(1 / 3, -8, 0.5, -8), UDim2.fromOffset(8, 8)
		grid.SortOrder, grid.Parent = Enum.SortOrder.LayoutOrder, gridHolder

		for index, sticker in CFG.Stickers do
			local btn = Instance.new("TextButton")
			btn.BackgroundColor3, btn.Font = sticker.Color, Enum.Font.FredokaOne
			btn.Text = sticker.Icon .. " " .. sticker.Name
			btn.TextColor3, btn.TextScaled, btn.LayoutOrder = SHADOW, true, index
			corner(btn, 14)
			label(btn)
			btn.Activated:Connect(function()
				local cb = onPick
				close()
				if cb then
					cb(index)
				end
			end)
			btn.Parent = gridHolder
			if index == 1 then
				firstButton = btn
			end
		end

		local closeBtn = Instance.new("TextButton")
		closeBtn.AnchorPoint, closeBtn.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -10)
		closeBtn.Size, closeBtn.BackgroundColor3 = UDim2.fromScale(0.4, 0.14), WARM_GLOW
		closeBtn.Font, closeBtn.Text, closeBtn.TextColor3, closeBtn.TextScaled =
			Enum.Font.FredokaOne, "Close", SHADOW, true
		corner(closeBtn, 12)
		label(closeBtn)
		closeBtn.Activated:Connect(close)
		closeBtn.Parent = panel

		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		return gui
	end

	local function open(cb: (number) -> ())
		onPick = cb
		local gui = screen or buildGui()
		screen = gui
		gui.Enabled = true
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = firstButton
		end
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				close()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
		openToken += 1
		local mine = openToken
		task.delay(CFG.PickSeconds, function()
			if openToken == mine then
				close()
			end
		end)
	end

	local function destroy()
		close()
		if screen then
			screen:Destroy()
			screen = nil
		end
	end

	return open, close, destroy
end

return LodgeStickerPicker
