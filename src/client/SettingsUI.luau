--!strict
-- Settings panel (issue #275): a gear button with Music and Sound effects sliders and Reduced
-- Motion and Goal Arrow (#335) toggles. A change applies at once through local player attributes (SoundFx and
-- PopImpact read them). After a short pause the whole set goes to the server, which checks,
-- saves and sends the real values back on the same attributes.
-- Sliders: drag with mouse or touch; the - and + buttons work for every input, gamepad included.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SettingsMath = require(ReplicatedStorage.Shared.SettingsMath)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

local Tuning = Config.Settings
local TOUCH_PX = 44
local player = Players.LocalPlayer
local SettingsUI = {}

local DEFAULTS: { [string]: number } = {
	MusicVolume = Config.Music.Volume,
	SfxVolume = Tuning.SfxDefault,
}

local function volume(attribute: string): number
	return SettingsMath.Volume(player:GetAttribute(attribute)) or DEFAULTS[attribute]
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

-- One label row and one [-] [track] [+] row. Returns the track and a setter for drags.
local function addSlider(
	panel: ScrollingFrame,
	order: number,
	title: string,
	attribute: string,
	changed: () -> ()
): (GuiObject, (number) -> ())
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 24)
	label.BackgroundTransparency = 1
	label.Font = UiStyle.Font
	label.TextSize = 18
	label.TextColor3 = UiStyle.Text
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.LayoutOrder = order
	label.ZIndex = 4
	label.Parent = panel

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, TOUCH_PX)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order + 1
	row.ZIndex = 4
	row.Parent = panel

	local minus = StoreUI.AddButton(row, "-")
	minus.Size = UDim2.fromOffset(TOUCH_PX, TOUCH_PX)
	minus.ZIndex = 4
	local plus = StoreUI.AddButton(row, "+")
	plus.AnchorPoint = Vector2.new(1, 0)
	plus.Position = UDim2.fromScale(1, 0)
	plus.Size = UDim2.fromOffset(TOUCH_PX, TOUCH_PX)
	plus.ZIndex = 4

	-- The whole 44 px tall strip is the drag target; the bar inside is just the picture.
	local track = Instance.new("TextButton")
	track.Name = attribute
	track.Text = ""
	track.AutoButtonColor = false
	track.Selectable = false -- gamepads use - and +
	track.BackgroundTransparency = 1
	track.Position = UDim2.fromOffset(TOUCH_PX + 8, 0)
	track.Size = UDim2.new(1, -2 * (TOUCH_PX + 8), 1, 0)
	track.ZIndex = 4
	track.Parent = row

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.fromScale(0, 0.5)
	bar.Size = UDim2.new(1, 0, 0, 16)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.ZIndex = 4
	UiStyle.Round(bar)
	UiStyle.Outline(bar)
	UiStyle.Gradient(bar, "grey")
	bar.Parent = track

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.ZIndex = 5
	UiStyle.Round(fill)
	UiStyle.Gradient(fill, "green")
	fill.Parent = bar

	local function refresh()
		local value = volume(attribute)
		label.Text = ("%s  %d%%"):format(title, math.round(value * 100))
		fill.Size = UDim2.fromScale(value, 1)
		fill.Visible = value > 0
	end
	local function set(value: number)
		player:SetAttribute(attribute, math.clamp(value, 0, 1))
		changed()
	end
	minus.Activated:Connect(function()
		set(volume(attribute) - Tuning.Step)
	end)
	plus.Activated:Connect(function()
		set(volume(attribute) + Tuning.Step)
	end)
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
	refresh()
	return track, set
end

function SettingsUI.Init()
	local remote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "SettingsUI"),
		RemoteNames.SaveSettings,
		"SettingsUI"
	)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	local panel, toggle = StoreUI.CreatePanel("Settings", "purple")
	if not panel or not toggle then
		return
	end
	panel.Selectable = false

	-- Waits for a pause in changes, then saves all four at once (stays under the rate limit).
	local sendToken = 0
	local function queueSend()
		sendToken += 1
		local token = sendToken
		task.delay(Tuning.SendDelay, function()
			if token == sendToken then
				remote:FireServer(
					volume("MusicVolume"),
					volume("SfxVolume"),
					player:GetAttribute("ReducedMotion") == true,
					player:GetAttribute("WorldArrow") == true,
					player:GetAttribute("LeashOff") == true
				)
			end
		end)
	end

	local drags: { [GuiObject]: (number) -> () } = {}
	local track, set = addSlider(panel, 1, "Music", "MusicVolume", queueSend)
	drags[track] = set
	local nowPlaying = Instance.new("TextLabel")
	nowPlaying.Size = UDim2.new(1, 0, 0, 20)
	nowPlaying.BackgroundTransparency = 1
	nowPlaying.Font = UiStyle.Font
	nowPlaying.TextSize = 14
	nowPlaying.TextColor3 = UiStyle.Text
	nowPlaying.TextXAlignment = Enum.TextXAlignment.Left
	nowPlaying.LayoutOrder = 3
	nowPlaying.ZIndex = 4
	nowPlaying.Parent = panel
	local function refreshNowPlaying()
		local name = player:GetAttribute("NowPlaying")
		nowPlaying.Text = if typeof(name) == "string" then "Now playing: " .. name else ""
		nowPlaying.Visible = nowPlaying.Text ~= "" and volume("MusicVolume") > 0
	end
	player:GetAttributeChangedSignal("NowPlaying"):Connect(refreshNowPlaying)
	player:GetAttributeChangedSignal("MusicVolume"):Connect(refreshNowPlaying)
	refreshNowPlaying()

	track, set = addSlider(panel, 4, "Sound effects", "SfxVolume", queueSend)
	drags[track] = set

	local motion = StoreUI.AddButton(panel, "")
	motion.LayoutOrder = 6
	motion.ZIndex = 4
	local function refreshMotion()
		motion.Text = if player:GetAttribute("ReducedMotion") == true
			then "Reduced Motion: On"
			else "Reduced Motion: Off"
	end
	motion.Activated:Connect(function()
		player:SetAttribute("ReducedMotion", player:GetAttribute("ReducedMotion") ~= true)
		queueSend()
	end)
	player:GetAttributeChangedSignal("ReducedMotion"):Connect(refreshMotion)
	refreshMotion()

	-- World arrow: off unless the player turns it on; points at the next world's gate.
	local arrow = StoreUI.AddButton(panel, "")
	arrow.LayoutOrder = 7
	arrow.ZIndex = 4
	local function refreshArrow()
		arrow.Text = if player:GetAttribute("WorldArrow") == true
			then "Arrow to next world: On"
			else "Arrow to next world: Off"
	end
	arrow.Activated:Connect(function()
		player:SetAttribute("WorldArrow", player:GetAttribute("WorldArrow") ~= true)
		queueSend()
	end)
	player:GetAttributeChangedSignal("WorldArrow"):Connect(refreshArrow)
	refreshArrow()

	-- Pet leash (#361): off = your Blob Babies float behind you with no leash line.
	local leash = StoreUI.AddButton(panel, "")
	leash.LayoutOrder = 8
	leash.ZIndex = 4
	local function refreshLeash()
		leash.Text = if player:GetAttribute("LeashOff") == true
			then "Pet leash: Off"
			else "Pet leash: On"
	end
	leash.Activated:Connect(function()
		player:SetAttribute("LeashOff", player:GetAttribute("LeashOff") ~= true)
		queueSend()
	end)
	player:GetAttributeChangedSignal("LeashOff"):Connect(refreshLeash)
	refreshLeash()

	-- Mouse and touch drags. Only X matters, so the top bar inset does not.
	local dragging: GuiObject? = nil
	local function dragTo(x: number)
		local active = dragging
		if active then
			local width = math.max(active.AbsoluteSize.X, 1)
			drags[active]((x - active.AbsolutePosition.X) / width)
		end
	end
	for slider in drags do
		slider.InputBegan:Connect(function(input)
			if isPointer(input) then
				dragging = slider
				panel.ScrollingEnabled = false -- a sideways drag must not scroll the card
				dragTo(input.Position.X)
			end
		end)
	end
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and isPointer(input) then
			dragging = nil
			panel.ScrollingEnabled = true
		end
	end)
end

return table.freeze(SettingsUI)
