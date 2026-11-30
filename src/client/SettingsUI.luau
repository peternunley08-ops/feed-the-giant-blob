--!strict

local Startup = require(script.Parent.Startup)

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SettingsMath = require(ReplicatedStorage.Shared.SettingsMath)

local player = Players.LocalPlayer
local idleColor = Color3.fromRGB(56, 44, 87)

local SettingsUI = {}

local function hudButton(name: string, text: string, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(64, 32)
	button.BackgroundColor3 = idleColor
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = text
	local textSizeConstraint = Instance.new("UITextSizeConstraint")
	textSizeConstraint.MaxTextSize = 14
	textSizeConstraint.Parent = button
	button.Parent = parent
	return button
end

local function rowButton(label: string, parent: Instance, layoutOrder: number): TextButton
	local row = hudButton(label .. "Row", label, parent)
	row.LayoutOrder = layoutOrder
	row.Size = UDim2.new(1, -8, 0, 36)
	row.TextXAlignment = Enum.TextXAlignment.Left
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = row
	return row
end

function SettingsUI.Init()
	local gui =
		Startup.Wait(Startup.Wait(player, "PlayerGui", "SettingsUI"), "BlobHUD", "SettingsUI")
	if not gui or not gui:IsA("ScreenGui") then
		return
	end
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "SettingsUI")
	local remote = remotes and Startup.Wait(remotes, RemoteNames.SetSettings, "SettingsUI")
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end

	-- Store sits at y=48 with center offset -105 (88 px wide). Below 442 px usable
	-- width its left edge passes x=72 and overlaps a left gear at (8, 48); tuck under
	-- the HUD button row on phones, and keep (8, 48) on wider layouts (Pops board at y=86).
	local toggle = hudButton("SettingsButton", utf8.char(0x2699), gui)
	toggle.AnchorPoint = Vector2.new(0, 0)
	toggle.Selectable = true
	local function fitGear()
		toggle.Position = if gui.AbsoluteSize.X < 442
			then UDim2.fromOffset(8, 86)
			else UDim2.fromOffset(8, 48)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGear)
	fitGear()

	local panel = Instance.new("Frame")
	panel.Name = "SettingsPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0.9, 0, 0, 168)
	panel.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 4
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(320, 200)
	limit.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = panel
	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 10)
	listPad.PaddingBottom = UDim.new(0, 10)
	listPad.Parent = panel

	local close = hudButton("Close", "Close", panel)
	close.LayoutOrder = 4
	close.Size = UDim2.new(1, -16, 0, 32)

	local musicRow = rowButton("Music: Full", panel, 1)
	local sfxRow = rowButton("Sound: Full", panel, 2)
	local gfxRow = rowButton("Low graphics: Off", panel, 3)

	local function readMusic(): string
		local value = player:GetAttribute("MusicVolume")
		return if SettingsMath.ValidVolume(value) then value else Config.Settings.DefaultMusicVolume
	end
	local function readSfx(): string
		local value = player:GetAttribute("SfxVolume")
		return if SettingsMath.ValidVolume(value) then value else Config.Settings.DefaultSfxVolume
	end
	local function readLow(): boolean
		local value = player:GetAttribute("LowGraphics")
		return if typeof(value) == "boolean" then value else Config.Settings.DefaultLowGraphics
	end

	local pendingMusic = readMusic()
	local pendingSfx = readSfx()
	local pendingLow = readLow()

	-- A server echo only resets a row after taps go quiet, so a late echo of an older
	-- tap can't rewind a newer one. Requests arrive in order, so the server ends on the last tap.
	local lastTap = { MusicVolume = -math.huge, SfxVolume = -math.huge, LowGraphics = -math.huge }
	local function settled(field: string): boolean
		return os.clock() - lastTap[field] >= Config.Settings.EchoQuietSeconds
	end

	local function resync()
		pendingMusic = if settled("MusicVolume") then readMusic() else pendingMusic
		pendingSfx = if settled("SfxVolume") then readSfx() else pendingSfx
		pendingLow = if settled("LowGraphics") then readLow() else pendingLow
	end

	local function refresh()
		musicRow.Text = "Music: " .. pendingMusic
		sfxRow.Text = "Sound effects: " .. pendingSfx
		gfxRow.Text = "Low graphics: " .. if pendingLow then "On" else "Off"
	end

	musicRow.Activated:Connect(function()
		pendingMusic = SettingsMath.NextVolume(pendingMusic)
		refresh()
		lastTap.MusicVolume = os.clock()
		remote:FireServer("MusicVolume", pendingMusic)
		-- If the rate limit dropped a tap, nothing echoes; snap back to the server value.
		task.delay(Config.Settings.EchoQuietSeconds + 0.05, function()
			resync()
			refresh()
		end)
	end)
	sfxRow.Activated:Connect(function()
		pendingSfx = SettingsMath.NextVolume(pendingSfx)
		refresh()
		lastTap.SfxVolume = os.clock()
		remote:FireServer("SfxVolume", pendingSfx)
		task.delay(Config.Settings.EchoQuietSeconds + 0.05, function()
			resync()
			refresh()
		end)
	end)
	gfxRow.Activated:Connect(function()
		pendingLow = not pendingLow
		refresh()
		lastTap.LowGraphics = os.clock()
		remote:FireServer("LowGraphics", pendingLow)
		task.delay(Config.Settings.EchoQuietSeconds + 0.05, function()
			resync()
			refresh()
		end)
	end)

	player:GetAttributeChangedSignal("MusicVolume"):Connect(function()
		if settled("MusicVolume") then
			pendingMusic = readMusic()
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("SfxVolume"):Connect(function()
		if settled("SfxVolume") then
			pendingSfx = readSfx()
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("LowGraphics"):Connect(function()
		if settled("LowGraphics") then
			pendingLow = readLow()
			refresh()
		end
	end)

	local closeActionName = "BlobHUD_Close_" .. panel.Name
	local function closePanel()
		panel.Visible = false
	end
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
		closePanel()
		if
			selected
			and (selected == toggle or selected:IsDescendantOf(panel))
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

	local function openClose()
		local opening = not panel.Visible
		if opening then
			for _, sibling in gui:GetChildren() do
				if
					sibling:IsA("ScrollingFrame")
					or (
						sibling:IsA("GuiObject")
						and (sibling.Name == "UpgradesPanel" or sibling.Name == "SettingsPanel")
						and sibling ~= panel
					)
				then
					sibling.Visible = false
				end
			end
		end
		panel.Visible = opening
		refresh()
	end
	toggle.Activated:Connect(openClose)
	close.Activated:Connect(closePanel)

	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			ContextActionService:BindActionAtPriority(
				closeActionName,
				closeOnButtonB,
				false,
				Enum.ContextActionPriority.High.Value,
				Enum.KeyCode.ButtonB
			)
			refresh()
		else
			unbindCloseAction()
		end
	end)

	refresh()
end

return table.freeze(SettingsUI)
