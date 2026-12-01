--!strict
-- Candy toy-box look shared by the HUD: chunky ink outline, glossy gradient, dark bottom lip, press bounce.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local Settings = Config.Ui
local INK = Color3.fromRGB(43, 29, 74)

local UiStyle = {}

UiStyle.Ink = INK
UiStyle.Cream = Color3.fromHex("FFF8EA")
UiStyle.Font = Enum.Font.FredokaOne

local function pair(top: string, bottom: string): { Color3 }
	return { Color3.fromHex(top), Color3.fromHex(bottom) }
end

-- Top, bottom of each candy gradient (from the design board).
local PALETTE: { [string]: { Color3 } } = {
	gold = pair("FFE26A", "FFB724"),
	green = pair("52E58B", "20B45D"),
	blue = pair("5DC7FF", "278BE6"),
	pink = pair("FF85C0", "E64891"),
	purple = pair("B07CFF", "7842E3"),
	orange = pair("FFB454", "ED7B1C"),
	red = pair("FF708C", "E5355A"),
	grey = pair("D9D2E6", "A79FB8"), -- locked / unavailable
	popFill = pair("6EF79A", "28C968"),
}

function UiStyle.Round(parent: GuiObject, radius: number?): UICorner
	local corner = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0)
	corner.Parent = parent
	return corner
end

-- Concentric corners for a box inset CardPadPx inside a card: same centre as the card's curve,
-- so the gap is even all round. Both strokes draw outside, so they count in the gap. Floored
-- at half the card radius so the two corners still read as a pair.
-- shortcut: no ease-back to the child's own radius for big pads; add it if a pad nears 2x CardRadius.
function UiStyle.InnerRadius(): number
	local gap = Settings.CardPadPx - Settings.StrokePx -- card's inner edge to the child's stroke
	return math.max(Settings.CardRadius - gap - Settings.StrokePx, Settings.CardRadius / 2)
end

function UiStyle.Outline(parent: GuiObject): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = Settings.StrokePx
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- Glossy top-to-bottom fill. lip = hard dark strip at the bottom (the bevel).
function UiStyle.SetGradient(gradient: UIGradient, kind: string, lip: boolean?)
	local colors = PALETTE[kind]
	local keys = { ColorSequenceKeypoint.new(0, colors[1]) }
	if lip then
		local edge = 1 - Settings.LipShare
		table.insert(keys, ColorSequenceKeypoint.new(edge, colors[2]))
		table.insert(keys, ColorSequenceKeypoint.new(math.min(edge + 0.001, 1), INK))
		table.insert(keys, ColorSequenceKeypoint.new(1, INK))
	else
		table.insert(keys, ColorSequenceKeypoint.new(1, colors[2]))
	end
	gradient.Color = ColorSequence.new(keys)
end

function UiStyle.Gradient(parent: GuiObject, kind: string, lip: boolean?): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	UiStyle.SetGradient(gradient, kind, lip)
	gradient.Parent = parent
	return gradient
end

-- Squash on press, spring back on release.
function UiStyle.Bounce(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Name = "PressScale"
	scale.Parent = button
	local function tweenTo(target: number)
		TweenService:Create(
			scale,
			TweenInfo.new(Settings.PressSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = target }
		):Play()
	end
	button.MouseButton1Down:Connect(function()
		tweenTo(Settings.PressScale)
	end)
	button.MouseButton1Up:Connect(function()
		tweenTo(1)
	end)
	button.MouseLeave:Connect(function()
		tweenTo(1)
	end)
	-- A touch that slides off and lifts never fires MouseButton1Up.
	button.InputEnded:Connect(function()
		tweenTo(1)
	end)
end

local function paintFace(face: TextLabel, kind: string)
	local dark = kind == "gold" or kind == "grey"
	face.TextColor3 = if dark then INK else Color3.new(1, 1, 1)
	face.TextStrokeTransparency = if dark then 1 else 0
end

-- Recolour a candy button (state changes) without fighting its gradient.
function UiStyle.SetKind(button: GuiButton, kind: string)
	local gradient = button:FindFirstChildOfClass("UIGradient")
	local face = button:FindFirstChild("Face")
	if gradient and face and face:IsA("TextLabel") then
		UiStyle.SetGradient(gradient, kind, true)
		paintFace(face, kind)
	end
end

-- Restyle a TextButton as a candy button. A UIGradient also tints its parent's text, so the
-- caption moves to a child label that follows button.Text.
function UiStyle.Candy(button: TextButton, kind: string)
	if button:FindFirstChild("Face") then
		return -- already candy
	end
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.BackgroundTransparency = 0
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	UiStyle.Round(button, UiStyle.InnerRadius())
	UiStyle.Outline(button)
	UiStyle.Gradient(button, kind, true)
	UiStyle.Bounce(button)

	local face = Instance.new("TextLabel")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.Size = UDim2.fromScale(1, 1 - Settings.LipShare)
	face.Font = UiStyle.Font
	face.TextScaled = true
	face.TextStrokeColor3 = INK
	paintFace(face, kind)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 18
	limit.MinTextSize = 10
	limit.Parent = face
	face.Text = button.Text
	face.Parent = button
	button.TextTransparency = 1
	button.TextStrokeTransparency = 1
	button:GetPropertyChangedSignal("Text"):Connect(function()
		face.Text = button.Text
	end)
	-- Global ZIndex draws a lower-Z child under its parent, so the caption tracks the button's Z.
	face.ZIndex = button.ZIndex
	button:GetPropertyChangedSignal("ZIndex"):Connect(function()
		face.ZIndex = button.ZIndex
	end)
end

-- Cream menu card with the dark outline.
function UiStyle.Card(frame: GuiObject)
	frame.BackgroundColor3 = UiStyle.Cream
	frame.BackgroundTransparency = 0
	UiStyle.Round(frame, Settings.CardRadius)
	UiStyle.Outline(frame)
end

-- Glossy coloured title strip with a big round red X. Caller places it and keeps a reference
-- to the returned label if the title changes.
function UiStyle.Header(
	parent: Instance,
	title: string,
	kind: string,
	onClose: () -> ()
): (Frame, TextLabel)
	local strip = Instance.new("Frame")
	strip.Name = "Header"
	strip.Size = UDim2.new(1, 0, 0, Settings.HeaderPx)
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.ZIndex = 4
	UiStyle.Round(strip, UiStyle.InnerRadius())
	UiStyle.Outline(strip)
	UiStyle.Gradient(strip, kind)

	local text = Instance.new("TextLabel")
	text.Name = "Title"
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(12, 0)
	text.Size = UDim2.new(1, -(Settings.CloseButtonPx + 24), 1, 0)
	text.Font = UiStyle.Font
	text.Text = title
	text.TextScaled = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = INK
	text.TextStrokeTransparency = 0
	text.ZIndex = 5
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 26
	limit.MinTextSize = 12
	limit.Parent = text
	text.Parent = strip

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -4, 0.5, 0)
	close.Size = UDim2.fromOffset(Settings.CloseButtonPx, Settings.CloseButtonPx)
	close.Text = "X"
	close.ZIndex = 5
	UiStyle.Candy(close, "red")
	UiStyle.Round(close) -- full radius: a circle
	close.Activated:Connect(onClose)
	close.Parent = strip

	strip.Parent = parent
	return strip, text
end

return table.freeze(UiStyle)
