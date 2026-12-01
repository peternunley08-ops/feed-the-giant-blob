--!strict
-- The tiny color picker for the wish lantern dock (issue #216): four big buttons, no text box.
-- Closes when you pick, tap outside, or after PickSeconds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local SETTINGS = Config.Season.WishDock
local SHADOW = Color3.fromRGB(28, 42, 82)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local PANEL_SCALE = Vector2.new(0.9, 0.5) -- of the screen, so a phone still gets big buttons
local PANEL_MAX = Vector2.new(440, 280)
local BUTTON_GAP = 8
local CORNER = 16

local WishPicker = {}

local gui: ScreenGui? = nil
local onPick: ((number) -> ())? = nil
local openCount = 0

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function WishPicker.close()
	openCount += 1 -- cancels the pending auto-close of an earlier open
	if gui then
		gui.Enabled = false
	end
end

local function build(): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = "WishPicker"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.Enabled = false

	local backdrop = Instance.new("TextButton")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = SHADOW
	backdrop.BackgroundTransparency = 0.55
	backdrop.AutoButtonColor = false
	backdrop.Text = ""
	backdrop.Activated:Connect(WishPicker.close)
	backdrop.Parent = screen

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(PANEL_SCALE.X, PANEL_SCALE.Y)
	panel.BackgroundColor3 = SHADOW
	corner(panel, CORNER + 4)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = PANEL_MAX
	limit.Parent = panel
	panel.Parent = backdrop

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.3)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "Make a wish!"
	title.TextColor3 = WARM_GLOW
	title.TextScaled = true
	title.Parent = panel

	local row = Instance.new("Frame")
	row.Position = UDim2.new(0, BUTTON_GAP, 0.3, 0)
	row.Size = UDim2.new(1, -2 * BUTTON_GAP, 0.62, 0)
	row.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, BUTTON_GAP)
	layout.Parent = row
	row.Parent = panel

	local count = #SETTINGS.Colors
	for index, preset in SETTINGS.Colors do
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1 / count, -BUTTON_GAP * (count - 1) / count, 1, 0)
		button.BackgroundColor3 = preset.Color
		button.Font = Enum.Font.FredokaOne
		button.Text = preset.Name
		button.TextColor3 = SHADOW
		button.TextScaled = true
		corner(button, CORNER)
		local textLimit = Instance.new("UITextSizeConstraint")
		textLimit.MaxTextSize = 22
		textLimit.MinTextSize = 12
		textLimit.Parent = button
		button.Activated:Connect(function()
			local pick = onPick
			WishPicker.close()
			if pick then
				pick(index)
			end
		end)
		button.Parent = row
	end

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return screen
end

function WishPicker.open(pick: (number) -> ())
	onPick = pick
	local screen = gui or build()
	gui = screen
	screen.Enabled = true
	openCount += 1
	local mine = openCount
	task.delay(SETTINGS.PickSeconds, function()
		if openCount == mine then
			WishPicker.close()
		end
	end)
end

return WishPicker
