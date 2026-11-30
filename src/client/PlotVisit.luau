--!strict
-- Visit-a-Blob Arrow (Masterplan 5.7). A "Visit Biggest" button shows while another player
-- has a blob. Tapping it draws a bright beam from you to the biggest other blob's plot
-- (by Tier, then Mass). The beam clears when you get within 20 studs or tap again.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Hud = require(script.Parent.HudController)

local PlotVisit = {}

local player = Players.LocalPlayer
local ARRIVE_STUDS = 20
local CHECK_SECONDS = 0.2
local BEAM_COLOR = Color3.fromRGB(255, 225, 60)

local button: TextButton
local guide: Folder? = nil
local guideToken = 0

local function numberAttribute(owner: Player, name: string): number
	local value = owner:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function biggestOther(): (Player?, BasePart?)
	local best: Player? = nil
	local bestBody: BasePart? = nil
	for _, other in Players:GetPlayers() do
		local body = if other ~= player then Hud.FindBlob(other) else nil
		if body then
			local better = not best
				or numberAttribute(other, "Tier") > numberAttribute(best, "Tier")
				or (
					numberAttribute(other, "Tier") == numberAttribute(best, "Tier")
					and numberAttribute(other, "Mass") > numberAttribute(best, "Mass")
				)
			if better then
				best, bestBody = other, body
			end
		end
	end
	return best, bestBody
end

-- Where a visitor stands: the plot's PlotSpawn pad, or the ground under the blob.
local function visitPoint(body: BasePart): Vector3
	local plot = body.Parent and body.Parent.Parent
	if plot then
		for _, part in CollectionService:GetTagged("PlotSpawn") do
			if part:IsA("BasePart") and part:IsDescendantOf(plot) then
				return part.Position
			end
		end
	end
	return body.Position - Vector3.new(0, body.Size.Y / 2, 0)
end

local function clearGuide()
	guideToken += 1
	if guide then
		guide:Destroy()
		guide = nil
	end
	button.Text = "Visit Biggest"
end

local function startGuide()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local owner, body = biggestOther()
	if not owner or not body or not root or not root:IsA("BasePart") then
		return
	end
	clearGuide()
	guideToken += 1
	local token = guideToken
	local target = visitPoint(body)

	local folder = Instance.new("Folder")
	folder.Name = "VisitGuide"
	guide = folder

	local marker = Instance.new("Part")
	marker.Name = "VisitMarker"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	marker.CastShadow = false
	marker.Transparency = 1
	marker.Size = Vector3.one
	marker.Position = target + Vector3.new(0, 3, 0)
	marker.Parent = folder

	local from = Instance.new("Attachment")
	from.Name = "VisitFrom"
	from.Parent = root
	local to = Instance.new("Attachment")
	to.Parent = marker
	-- The attachment on the character is cleaned up with the guide.
	folder.Destroying:Connect(function()
		from:Destroy()
	end)

	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(BEAM_COLOR)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Width0 = 1.6
	beam.Width1 = 0.6
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	beam.Segments = 20
	beam.CurveSize0 = 12
	beam.Parent = marker

	local sign = Instance.new("BillboardGui")
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.Size = UDim2.fromOffset(180, 50)
	sign.StudsOffset = Vector3.new(0, 4, 0)
	sign.Parent = marker
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = BEAM_COLOR
	label.TextStrokeTransparency = 0.3
	label.Text = "⬇ " .. owner.DisplayName .. "'s blob"
	label.Parent = sign

	folder.Parent = workspace
	button.Text = "Stop Visit"

	task.spawn(function()
		while guideToken == token do
			local here = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local flat = here
				and here:IsA("BasePart")
				and (here.Position - target) * Vector3.new(1, 0, 1)
			if not flat or flat.Magnitude <= ARRIVE_STUDS or owner.Parent ~= Players then
				clearGuide()
				return
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PlotVisit"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Left edge, just below the screen's middle: clear of the top HUD (Y = 6..120), the
	-- bottom-right THROW/Jump buttons, and the phone thumbstick's corner.
	button = Instance.new("TextButton")
	button.Name = "VisitBiggest"
	button.Text = "Visit Biggest"
	button.AnchorPoint = Vector2.new(0, 0)
	button.Position = UDim2.new(0, 8, 0.5, 30)
	button.Size = UDim2.fromOffset(84, 44)
	button.BackgroundColor3 = Color3.fromRGB(60, 150, 230)
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextStrokeTransparency = 0.6
	button.Visible = false
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 16
	limit.MinTextSize = 12
	limit.Parent = button

	button.Activated:Connect(function()
		if guide then
			clearGuide()
		else
			startGuide()
		end
	end)
end

function PlotVisit.Init()
	build()
	player.CharacterRemoving:Connect(clearGuide)
	task.spawn(function()
		while button.Parent do
			local other = biggestOther()
			button.Visible = other ~= nil or guide ~= nil
			task.wait(1)
		end
	end)
end

return table.freeze(PlotVisit)
