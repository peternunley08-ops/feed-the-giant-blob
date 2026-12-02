--!strict
-- Mood billboard builder and presenter (audit D.8). Static pill style updates on mood change;
-- scale pulse runs only while the bubble is within MaxDistance of the camera.

local Workspace = game:GetService("Workspace")

export type Mood = "Idle" | "Happy" | "Hungry" | "Stuffed" | "Ready" | "Sleepy" | "Proud"

export type MoodBubble = {
	billboard: BillboardGui,
	frame: Frame,
	label: TextLabel,
	labelStroke: UIStroke,
	scale: UIScale,
	presentedMood: Mood?,
}

type MoodStyle = { text: string, bg: Color3, fg: Color3, stroke: boolean }

local MOOD_STYLES: { [Mood]: MoodStyle? } = {
	Proud = {
		text = "NEW!",
		bg = Color3.fromRGB(255, 211, 65),
		fg = Color3.fromRGB(38, 26, 62),
		stroke = false,
	},
	Ready = {
		text = "FULL - POP ME!",
		bg = Color3.fromRGB(255, 211, 65),
		fg = Color3.fromRGB(38, 26, 62),
		stroke = false,
	},
	Sleepy = {
		text = "Zzz - feed me!",
		bg = Color3.fromRGB(72, 66, 128),
		fg = Color3.fromRGB(224, 232, 255),
		stroke = true,
	},
	Hungry = {
		text = "HUNGRY!",
		bg = Color3.fromRGB(245, 108, 66),
		fg = Color3.new(1, 1, 1),
		stroke = true,
	},
	Stuffed = {
		text = "SO FULL!",
		bg = Color3.fromRGB(228, 92, 164),
		fg = Color3.new(1, 1, 1),
		stroke = true,
	},
	Happy = nil,
	Idle = nil,
}

local BlobMoodBubble = {}

local function isInRange(body: BasePart, billboard: BillboardGui): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	return (camera.CFrame.Position - body.Position).Magnitude <= billboard.MaxDistance
end

function BlobMoodBubble.IsInRange(body: BasePart, bubble: MoodBubble): boolean
	return isInRange(body, bubble.billboard)
end

function BlobMoodBubble.Create(gui: ScreenGui, body: BasePart): MoodBubble
	-- Centered on the same anchor as HudController's progress bar (body.Size.Y / 2 + 2),
	-- with the pill pinned at the top of a 112px container so it stays cleanly above the bar
	-- at every blob scale and camera distance.
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "MoodBubble"
	billboard.Adornee = body
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Size = UDim2.fromOffset(188, 112)
	billboard.StudsOffsetWorldSpace = Vector3.yAxis * (body.Size.Y / 2 + 2)
	billboard.Enabled = false
	billboard.Parent = gui

	local frame = Instance.new("Frame")
	frame.Name = "Pill"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 2)
	frame.Size = UDim2.fromScale(1, 0.28)
	frame.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(30, 24, 56)
	stroke.Thickness = 2
	stroke.Parent = frame

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -12, 1, -4)
	label.Position = UDim2.fromOffset(6, 2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.Active = false
	label.Parent = frame

	local labelStroke = Instance.new("UIStroke")
	labelStroke.Color = Color3.fromRGB(30, 24, 56)
	labelStroke.Thickness = 1.5
	labelStroke.Enabled = false
	labelStroke.Parent = label

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 16
	textLimit.MinTextSize = 14
	textLimit.Parent = label

	return {
		billboard = billboard,
		frame = frame,
		label = label,
		labelStroke = labelStroke,
		scale = scale,
		presentedMood = nil,
	}
end

function BlobMoodBubble.Destroy(bubble: MoodBubble)
	bubble.billboard:Destroy()
end

function BlobMoodBubble.Present(bubble: MoodBubble, body: BasePart, mood: Mood, now: number)
	if not isInRange(body, bubble.billboard) then
		bubble.billboard.Enabled = false
		return
	end

	bubble.billboard.StudsOffsetWorldSpace = Vector3.yAxis * (body.Size.Y / 2 + 2)

	local needsPresentation = not bubble.billboard.Enabled or bubble.presentedMood ~= mood
	if needsPresentation then
		bubble.presentedMood = mood
		local style = MOOD_STYLES[mood]
		if not style then
			bubble.billboard.Enabled = false
		else
			bubble.billboard.Enabled = true
			bubble.label.Text = style.text
			bubble.frame.BackgroundColor3 = style.bg
			bubble.label.TextColor3 = style.fg
			bubble.labelStroke.Enabled = style.stroke
		end
	end

	local style = MOOD_STYLES[mood]
	if not style then
		return
	end
	if mood == "Ready" then
		bubble.scale.Scale = 1 + math.sin(now * 8) * 0.08
	elseif mood == "Sleepy" then
		bubble.scale.Scale = 0.96 + math.sin(now * 2.5) * 0.04
	else
		bubble.scale.Scale = 1
	end
end

return table.freeze(BlobMoodBubble)
