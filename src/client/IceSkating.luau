--!strict
-- Lake ice skating + skate rental shack (issue #221). Free and client-only: other players
-- do not see your skates. Builds a wooden shack with a skate rack, warm lantern and sign at
-- the lake shore; renting welds chunky skates to R15 feet (or R6 legs) and enables smooth
-- horizontal gliding, a faint sparkle trail between the blades and a speed-scaled glide sound.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local IceSkatingMath = require(ReplicatedStorage.Shared.IceSkatingMath)
local WishLanternMath = require(ReplicatedStorage.Shared.WishLanternMath)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local CFG = Config.Season.Skating
local LAKE = Config.Season.Scenes.Lake
local Block = BlobmasParts.Block
local WHITE, SNOW, RED = BlobmasParts.WHITE, BlobmasParts.SNOW, BlobmasParts.RED
local PINE, COAL = BlobmasParts.PINE, BlobmasParts.COAL

local SHADOW = Color3.fromRGB(28, 42, 82)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local WOOD = Color3.fromRGB(120, 82, 52)
local WOOD_DARK = Color3.fromRGB(82, 54, 36)
local ROOF_RED = Color3.fromRGB(150, 60, 55)
local BLADE_METAL = Color3.fromRGB(215, 228, 240)
local ICE_TRAIL = Color3.fromRGB(210, 238, 255)
local RACK_COLORS = { WHITE, RED, Color3.fromRGB(80, 145, 210), PINE, COAL }
local PLANKS, MAT_WOOD, MAT_SNOW, MAT_METAL =
	Enum.Material.WoodPlanks, Enum.Material.Wood, Enum.Material.Snow, Enum.Material.Metal
local v3, cf = Vector3.new, CFrame.new

-- Structural dimensions (studs / degrees) for the shack and skate models.
local RACK_SCALE, WORN_SCALE = 1.15, 1
local SOLE_TO_BLADE, WORN_FOOT_LIFT = 0.3, 0.16
local ROOF_PITCH_DEG, PAIR_SPACING, RACK_Z = 24, 0.85, 1.65
local RACK_Y = { 2.35, 4.15 }
local MAX_DT, SOUND_CUTOFF = 0.1, 0.005

local IceSkating = {}

-- Builds one chunky skate (origin at sole center, toe facing -Z). Rack skates use the cheap
-- 4-part variant (boot, sole, blade); worn skates add the snow cuff trim. Returns the blade.
local function buildSkate(
	B: BlobmasParts.Builder,
	origin: CFrame,
	bootColor: Color3,
	s: number,
	weldTo: BasePart?
): Part
	local function add(size: Vector3, at: CFrame, color: Color3, mat: Enum.Material?): Part
		local p = B.part(Block, size * s, origin * at, color, mat)
		if weldTo then
			p.Anchored = false
			p.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = weldTo, p, p
		end
		return p
	end

	add(v3(0.62, 0.72, 0.68), cf(0, 0.48 * s, 0.14 * s), bootColor)
	if weldTo then
		add(v3(0.68, 0.18, 0.74), cf(0, 0.82 * s, 0.14 * s), WHITE, MAT_SNOW)
	end
	add(v3(0.64, 0.38, 1.18), cf(0, 0.24 * s, -0.14 * s), bootColor)
	add(v3(0.66, 0.12, 1.26), cf(0, 0.01 * s, -0.12 * s), COAL)
	return add(v3(0.08, 0.26, 1.38), cf(0, -0.17 * s, -0.12 * s), BLADE_METAL, MAT_METAL)
end

local function buildShack(folder: Folder, base: CFrame): ProximityPrompt
	local B = BlobmasParts.makeBuilder(folder)
	local function box(
		size: Vector3,
		at: CFrame,
		color: Color3,
		mat: Enum.Material?,
		isSolid: boolean?
	): Part
		local p = B.part(Block, size, base * at, color, mat)
		if isSolid then
			p.CanCollide = true
		end
		return p
	end

	-- Floor deck, back wall, side walls, four corner posts and front plank counter.
	box(v3(8.6, 0.5, 5.8), cf(0, 0.25, 0), WOOD, PLANKS, true)
	box(v3(8, 6.2, 0.45), cf(0, 3.4, 2.45), WOOD, PLANKS, true)
	for _, x in { -3.85, 3.85 } do
		box(v3(0.45, 6.2, 5), cf(x, 3.4, 0), WOOD, PLANKS, true)
		for _, z in { -2.4, 2.4 } do
			box(v3(0.55, 6.4, 0.55), cf(x, 3.45, z), WOOD_DARK, MAT_WOOD, true)
		end
	end
	box(v3(7.4, 2.8, 0.6), cf(0, 1.65, -2.4), WOOD, PLANKS, true)
	box(v3(8.2, 0.35, 1.5), cf(0, 3.15, -2.55), WOOD_DARK, PLANKS, true)
	box(v3(8.2, 0.45, 0.45), cf(0, 6.5, -2.4), WOOD_DARK, MAT_WOOD)

	-- Pitched roof with a snow blanket on top.
	for _, side in { -1, 1 } do
		local slope = cf(0, 7.5, 1.75 * side) * CFrame.Angles(math.rad(ROOF_PITCH_DEG) * side, 0, 0)
		box(v3(9.6, 0.45, 4.6), slope, ROOF_RED, MAT_WOOD)
		box(v3(9.7, 0.35, 4.65), slope * cf(0, 0.36, 0), SNOW, MAT_SNOW)
	end

	-- Carved sign facing the lake (-Z = Enum.NormalId.Front).
	local board = box(v3(6.2, 1.35, 0.3), cf(0, 6.45, -2.85), WOOD_DARK, MAT_WOOD)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Parent = Enum.NormalId.Front, 0.25, board
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.Font, label.Text = Enum.Font.FredokaOne, "Skate Rental · Free"
	label.TextColor3, label.TextStrokeColor3 = WARM_GLOW, SHADOW
	label.TextStrokeTransparency, label.TextScaled, label.Parent = 0.2, true, gui

	-- Hanging warm lantern under the front eave, clear of the sign.
	local lPos = cf(-3.2, 5.45, -3.15)
	box(v3(0.12, 1.1, 0.12), lPos * cf(0, 0.9, 0), COAL, MAT_METAL)
	box(v3(0.95, 0.2, 0.95), lPos * cf(0, 0.45, 0), COAL, MAT_METAL)
	box(v3(0.95, 0.2, 0.95), lPos * cf(0, -0.45, 0), COAL, MAT_METAL)
	local glow = box(v3(0.75, 0.85, 0.75), lPos, WARM_GLOW, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range =
		WARM_GLOW, CFG.LanternLightBrightness, CFG.LanternLightRange
	light.Parent = glow

	-- Two-shelf skate rack along the back wall holding CFG.RackPairs pairs of chunky skates.
	for _, x in { -2.85, 2.85 } do
		box(v3(0.28, 4.4, 0.28), cf(x, 2.7, RACK_Z), WOOD_DARK, MAT_WOOD)
	end
	for _, y in RACK_Y do
		box(v3(6, 0.22, 1.35), cf(0, y, RACK_Z), WOOD_DARK, MAT_WOOD)
	end
	local topCount = math.ceil(CFG.RackPairs / 2)
	for pair = 1, CFG.RackPairs do
		local isTop = pair <= topCount
		local rowCount = if isTop then topCount else CFG.RackPairs - topCount
		local slot = if isTop then pair else pair - topCount
		local xCenter = (slot - (rowCount + 1) / 2) * (5.2 / math.max(rowCount, 1))
		local shelfTop = (if isTop then RACK_Y[2] else RACK_Y[1])
			+ 0.11
			+ SOLE_TO_BLADE * RACK_SCALE
		local color = RACK_COLORS[(pair - 1) % #RACK_COLORS + 1]
		for _, side in { -1, 1 } do
			local skateCf = base
				* cf(xCenter + side * PAIR_SPACING / 2, shelfTop, RACK_Z)
				* CFrame.Angles(0, math.rad(side * -10), 0)
			buildSkate(B, skateCf, color, RACK_SCALE)
		end
	end

	-- Invisible prompt anchor right above the counter.
	local anchor = box(Vector3.one, cf(0, 3.8, -2.7), WHITE)
	anchor.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Rent skates", "Skate Rental"
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = CFG.PromptDistance, false
	prompt.Parent = anchor
	return prompt
end

local function findFeet(character: Model): (BasePart?, BasePart?)
	local left = character:FindFirstChild("LeftFoot") or character:FindFirstChild("Left Leg")
	local right = character:FindFirstChild("RightFoot") or character:FindFirstChild("Right Leg")
	return if left and left:IsA("BasePart") then left else nil,
		if right and right:IsA("BasePart") then right else nil
end

function IceSkating.start(decorFolder: Folder)
	if not Config.Season.Christmas then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "IceSkating"
	folder.Parent = decorFolder

	local shackBase =
		WishLanternMath.dockCFrame(LAKE.Center, LAKE.Radius, CFG.ShackAngle, CFG.ShackShoreOffset)
	local prompt = buildShack(folder, shackBase)

	local glideSound = Instance.new("Sound")
	glideSound.Name, glideSound.SoundId = "IceSkateGlide", "rbxassetid://" .. Config.Sounds.Throw.Id
	glideSound.Looped, glideSound.Volume = true, 0
	glideSound.PlaybackSpeed, glideSound.Parent = CFG.GlideSoundPitchMin, folder

	local player = Players.LocalPlayer
	local wearing, wasOnIce, soundGrouped, soundVol = false, false, false, 0
	local wornModel: Model? = nil
	local skateTrail: Trail? = nil
	local glideVel = Vector3.zero

	local function removeSkates()
		wearing, wasOnIce, glideVel, skateTrail = false, false, Vector3.zero, nil
		if wornModel then
			wornModel:Destroy()
			wornModel = nil
		end
		prompt.ActionText = "Rent skates"
	end

	local function wearSkates(character: Model)
		removeSkates()
		local leftFoot, rightFoot = findFeet(character)
		if not leftFoot and not rightFoot then
			return
		end
		local model = Instance.new("Model")
		model.Name, model.Parent = "BlobmasSkates", character
		local B = BlobmasParts.makeBuilder(model)
		local function fit(foot: BasePart?): Part?
			if not foot then
				return nil
			end
			local at = foot.CFrame * cf(0, -foot.Size.Y / 2 + WORN_FOOT_LIFT, 0)
			return buildSkate(B, at, WHITE, WORN_SCALE, foot)
		end
		local leftBlade, rightBlade = fit(leftFoot), fit(rightFoot)
		if leftBlade and rightBlade then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = v3(0, -0.08, 0.35), v3(0, -0.08, 0.35)
			a0.Parent, a1.Parent = leftBlade, rightBlade
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(WHITE, ICE_TRAIL)
			trail.Transparency = NumberSequence.new(0.45, 1)
			trail.WidthScale = NumberSequence.new(1, 0.25)
			trail.LightEmission, trail.Lifetime, trail.MinLength = 0.9, CFG.TrailLifetime, 0.1
			trail.Enabled, trail.Parent = false, model
			skateTrail = trail
		end
		wornModel, wearing, prompt.ActionText = model, true, "Return skates"
	end

	local promptConn = prompt.Triggered:Connect(function()
		if wearing then
			removeSkates()
		elseif player.Character then
			wearSkates(player.Character)
		end
	end)
	local addedConn = player.CharacterAdded:Connect(removeSkates)
	local removingConn = player.CharacterRemoving:Connect(removeSkates)

	local heartbeatConn = RunService.Heartbeat:Connect(function(rawDt)
		if wearing and (not wornModel or not wornModel.Parent) then
			removeSkates()
		end
		if not wearing and soundVol == 0 then
			return
		end
		local dt = math.min(rawDt, MAX_DT)
		if not soundGrouped then
			local group = SoundFx.SfxGroup()
			if group then
				glideSound.SoundGroup, soundGrouped = group, true
			end
		end
		local character = if wearing then player.Character else nil
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local rootInst = character and character:FindFirstChild("HumanoidRootPart")
		local root = if rootInst and rootInst:IsA("BasePart") then rootInst else nil
		local floor = if humanoid then humanoid.FloorMaterial else Enum.Material.Air
		local onIce = wearing
			and humanoid ~= nil
			and root ~= nil
			and humanoid.Health > 0
			and (floor == Enum.Material.Ice or (wasOnIce and floor == Enum.Material.Air))
			and IceSkatingMath.isOnLake(
				root.Position,
				LAKE.Center,
				LAKE.Radius,
				LAKE.LobeOffset,
				LAKE.LobeRadiusScale
			)

		local targetVol, targetPitch = 0, CFG.GlideSoundPitchMin
		if onIce and root and humanoid then
			local cur = root.AssemblyLinearVelocity
			if not wasOnIce then
				if skateTrail then
					skateTrail:Clear()
				end
				glideVel = IceSkatingMath.stepVelocity(cur, Vector3.zero, 0, CFG)
				wasOnIce = true
			else
				glideVel = IceSkatingMath.releaseBlocked(glideVel, cur, CFG.BlockedRatio)
			end
			glideVel = IceSkatingMath.stepVelocity(glideVel, humanoid.MoveDirection, dt, CFG)
			root.AssemblyLinearVelocity = v3(glideVel.X, cur.Y, glideVel.Z)
			local speed = glideVel.Magnitude
			local bladesDown = floor == Enum.Material.Ice
			if skateTrail then
				skateTrail.Enabled = bladesDown and speed >= CFG.EffectMinSpeed
			end
			if bladesDown then
				targetVol, targetPitch = IceSkatingMath.soundLevels(speed, CFG)
			end
		else
			wasOnIce, glideVel = false, Vector3.zero
			if skateTrail then
				skateTrail.Enabled = false
			end
		end

		if soundGrouped then
			soundVol += (targetVol - soundVol) * (1 - math.exp(-CFG.SoundFadeRate * dt))
			if targetVol == 0 and soundVol < SOUND_CUTOFF then
				soundVol = 0
			end
			glideSound.Volume = soundVol
			if targetVol > 0 then
				glideSound.PlaybackSpeed = targetPitch
			end
			if soundVol > 0 and not glideSound.IsPlaying then
				glideSound:Play()
			elseif soundVol == 0 and glideSound.IsPlaying then
				glideSound:Stop()
			end
		end
	end)

	folder.Destroying:Connect(function()
		heartbeatConn:Disconnect()
		promptConn:Disconnect()
		addedConn:Disconnect()
		removingConn:Disconnect()
		removeSkates()
		glideSound:Stop()
	end)
end

return IceSkating
