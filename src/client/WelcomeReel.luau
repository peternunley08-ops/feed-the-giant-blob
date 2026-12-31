--!strict
-- Berry Burst. The Blender pose sheet drives the live viewport at the same 30 fps.
local RunService = game:GetService("RunService")
local settings = require(game:GetService("ReplicatedStorage").Shared.Config).Welcome
local FoodFx = require(script.Parent.FoodFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local WelcomeReel = {}

-- Frame, width, height, mouth opening, eye opening, lean in radians.
local poses = {
	{ 1, 1, 1, 0.69, 1, 0 },
	{ 11, 1.026, 0.952, 0.6, 1, 0.02 },
	{ 17, 1, 1, 0.71, 0.075, 0 },
	{ 21, 0.96, 1.07, 0.85, 1.09, -0.04 },
	{ 30, 1, 1, 0.97, 1.02, -0.07 },
	{ 39, 1.034, 0.93, 1.17, 1.08, -0.035 },
	{ 48, 1.079, 0.87, 1.52, 1.1, -0.012 },
	{ 53, 1.055, 0.9, 1.55, 0.9, 0 },
	{ 54, 1.159, 0.74, 0.5, 0.08, 0 },
	{ 56, 1.14, 0.765, 0.24, 0.1, 0 },
	{ 60, 0.923, 1.175, 0.32, 0.66, 0.015 },
	{ 66, 1.062, 0.914, 0.46, 0.52, 0 },
	{ 73, 1.01, 1.045, 0.57, 0.93, 0 },
	{ 81, 1.095, 1.09, 0.87, 1.05, 0.015 },
	{ 88, 1.1, 1.137, 0.91, 1.06, -0.01 },
	{ 94, 1.17, 1.11, 0.74, 1, 0.01 },
	{ 99, 1.32, 0.76, 0.37, 0.13, 0 },
	{ 102, 1.28, 0.84, 0.65, 0.22, 0 },
	{ 106, 0.955, 1.32, 1.13, 1.14, 0 },
	{ 190, 0.84, 0.87, 0.6, 1, 0 },
	{ 202, 0.8, 0.97, 0.8, 1, 0 },
	{ 208, 1.12, 0.71, 0.34, 0.05, 0 },
	{ 214, 0.924, 1.127, 0.62, 0.83, 0 },
	{ 220, 1.05, 0.915, 0.59, 0.68, 0.02 },
	{ 227, 0.989, 1.025, 0.65, 1, 0 },
	{ 234, 1.015, 0.975, 0.73, 1, 0.01 },
	{ 240, 1, 1, 0.69, 1, 0 },
}

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function WelcomeReel.Pose(frame: number): (number, number, number, number, number)
	for i = 2, #poses do
		local a, b = poses[i - 1], poses[i]
		if frame <= b[1] then
			local t = ease((frame - a[1]) / (b[1] - a[1]))
			local function sample(k: number): number
				return a[k] + (b[k] - a[k]) * t
			end
			return sample(2), sample(3), sample(4), sample(5), sample(6)
		end
	end
	return 1, 1, 0.69, 1, 0
end

local function reward(viewport: ViewportFrame): Model
	local coin = Instance.new("Model")
	coin.Name = "SunCoin"
	local function piece(pos: Vector3, size: Vector3, color: Color3, disk: boolean?)
		local part = Instance.new("Part")
		part.Anchored = true
		part.Shape = if disk then Enum.PartType.Cylinder else Enum.PartType.Ball
		part.Size = size
		part.CFrame = CFrame.new(pos) * CFrame.Angles(0, if disk then math.pi / 2 else 0, 0)
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color
		part.Parent = coin
	end
	local rim = Color3.fromRGB(255, 224, 91)
	local ink = Color3.fromRGB(76, 38, 25)
	piece(Vector3.zero, Vector3.new(0.42, 4.2, 4.2), rim, true)
	piece(Vector3.new(0, 0, 0.21), Vector3.new(0.08, 3.7, 3.7), Color3.fromRGB(242, 144, 28), true)
	piece(Vector3.new(0, 0, 0.27), Vector3.new(2.65, 2.38, 0.46), rim)
	for _, x in { -0.51, 0.51 } do
		piece(Vector3.new(x, 0.21, 0.47), Vector3.new(0.32, 0.45, 0.09), ink)
		piece(Vector3.new(x - 0.05, 0.29, 0.51), Vector3.new(0.1, 0.12, 0.04), Color3.new(1, 1, 1))
		piece(
			Vector3.new(x * 1.57, -0.1, 0.46),
			Vector3.new(0.36, 0.18, 0.06),
			Color3.fromRGB(255, 104, 116)
		)
	end
	piece(Vector3.new(0, -0.29, 0.5), Vector3.new(0.68, 0.53, 0.1), ink)
	piece(Vector3.new(0, -0.41, 0.55), Vector3.new(0.37, 0.18, 0.04), Color3.fromRGB(255, 104, 116))
	coin.WorldPivot = CFrame.identity
	coin.Parent = viewport
	return coin
end

function WelcomeReel.Play(viewport: ViewportFrame, camera: Camera, blob: Model): RBXScriptConnection
	local berry = FoodFx.PreviewBerry()
	berry.Parent = viewport
	local coin = reward(viewport)
	local parts = {}
	for _, part in blob:GetChildren() do
		if part:IsA("BasePart") then
			local name = part.Name
			local mouth = name == "Mouth" or name == "MouthRim" or name == "Tongue"
			local eye = name:match("^Eye") or name:match("^Pupil") or name:match("^Shine")
			table.insert(parts, {
				part = part,
				base = part.CFrame,
				size = part.Size,
				anchor = if mouth then 2.22 elseif eye then 3.85 else nil,
			})
		end
	end
	local sparks = {}
	for i = 1, 16 do
		local sparkle = Instance.new("Part")
		sparkle.Anchored = true
		sparkle.Size = Vector3.new(0.14, 0.33, 0.09)
		sparkle.Color = Color3.fromHSV(i / 16, 0.78, 0.98)
		sparkle.Parent = viewport
		table.insert(sparks, sparkle)
	end
	local rest = camera.CFrame
	local away = CFrame.new(0, -50, 0)
	berry:PivotTo(away)
	coin:PivotTo(away)
	local started = os.clock()
	local last = 0
	return RunService.Heartbeat:Connect(function()
		if
			not viewport.Parent
			or not viewport.Parent:IsA("GuiObject")
			or not viewport.Parent.Visible
		then
			return
		end
		local frame = if PopImpact.ReducedMotion()
			then 1
			else math.floor((os.clock() - started) * settings.ReelFps) % 240 + 1
		if frame == last then
			return
		end
		last = frame
		local wide, high, open, eyes, lean = WelcomeReel.Pose(frame)
		local visible = frame < 107 or frame >= 191
		local lift = if frame >= 191 then 10 * (1 - ease((frame - 191) / 17)) else 0
		local basis = CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, lean)
		local stretch = Vector3.new(wide, high, wide)
		for _, item in parts do
			local part = item.part
			part.LocalTransparencyModifier = if visible then 0 else 1
			if visible then
				local anchor = item.anchor
				local height = if anchor == 2.22 then open elseif anchor then eyes else 1
				local offset = item.base.Position
				if anchor then
					offset += Vector3.yAxis * (offset.Y - anchor) * (height - 1)
				end
				part.Size = item.size * stretch * Vector3.new(1, height, 1)
				part.CFrame = basis * CFrame.new(offset * stretch) * item.base.Rotation
			end
		end
		local distance = math.max(0, math.max(wide, high) - 1) * 10
		camera.CFrame = rest * CFrame.new(0, math.max(0, high - 1) * 3, distance)
		if frame >= 20 and frame <= 55 then
			local t = math.min(1, (frame - 20) / 33)
			local pos = Vector3.new(-6 * (1 - t), 2.22 * high + 8.3 * t * (1 - t), wide * 3.4)
			berry:ScaleTo(1.15 - 0.98 * ease((frame - 53) / 2))
			berry:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 2 * t, 1 - t))
		else
			berry:PivotTo(away)
		end
		if frame >= 107 and frame <= 190 then
			local spin = 1 - ease((frame - 107) / 36)
			local up = ease((frame - 178) / 12)
			coin:PivotTo(
				CFrame.new(0, 3 + 0.22 * math.sin(frame * 0.19) + up * 7, 0)
					* CFrame.Angles(0, spin * math.pi * 3 + 0.16 * math.sin(frame * 0.15), 0)
			)
		else
			coin:PivotTo(away)
		end
		for i, sparkle in sparks do
			local t = (frame - 107) / 42
			local angle = i * math.pi / 8
			local pos = Vector3.new(
				math.cos(angle) * (1 + t * 5),
				3 + math.sin(angle) * (1 + t * 4) + 5 * t - 10 * t * t,
				1
			)
			sparkle.CFrame = if t >= 0 and t < 1
				then CFrame.new(pos) * CFrame.Angles(angle, 0, angle + 10 * t)
				else away
		end
	end)
end

return table.freeze(WelcomeReel)
