--!strict
-- Village interiors (issue #224): VillageHomes calls addDoor / addHearth / seat while it builds
-- each building; start() then runs one Heartbeat loop that swings the doors open as the local
-- player nears and flickers the home hearths (culled by camera distance). Cosmetic and built on
-- each client. The door never collides, so the doorway stays walkable. The shop bell on
-- entering a room is IndoorAmbience's, so the doors make no sound of their own.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local VillageInteriorsMath = require(ReplicatedStorage.Shared.VillageInteriorsMath)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local CFG = Config.Season.Interiors
local DOOR, HEARTH = CFG.Door, CFG.Hearth

local WOOD = Color3.fromRGB(120, 82, 52)
local WOOD_LIGHT = Color3.fromRGB(140, 98, 62)
local WOOD_DARK = Color3.fromRGB(82, 54, 36)
local STONE = Color3.fromRGB(128, 124, 130)
local BRASS = Color3.fromRGB(214, 168, 62)
local EMBER = Color3.fromRGB(255, 150, 60)
local FIRE_EDGE = Color3.fromRGB(255, 90, 30)
local EMBER_LIFETIME = NumberRange.new(1.2, 2.2)
local EMBER_SPEED = NumberRange.new(2, 4)
local EMBER_SPREAD = Vector2.new(25, 25)
local EMBER_SIZE = 0.18
local PHASE_STEP = 2.4 -- radians between neighbouring hearths' flicker

local DOOR_W, DOOR_H = VillageHomesLayout.DOOR_WIDTH, VillageHomesLayout.DOOR_HEIGHT
local F, HD, T = VillageHomesLayout.FLOOR, VillageHomesLayout.DEPTH / 2, VillageHomesLayout.WALL
local DOOR_TAG, HEARTH_TAG = "VillageDoor", "VillageHearth"
local OPEN_RADIANS = math.rad(DOOR.OpenDegrees)

local VillageInteriors = {}

-- A hinged door in the doorway of the building whose ground-level base is `base`. Built shut;
-- the model's pivot is the hinge, so start() swings it with PivotTo.
function VillageInteriors.addDoor(model: Model, base: CFrame)
	local door = Instance.new("Model")
	door.Name = "Door"
	local B = BlobmasParts.makeBuilder(door)
	local hinge = base * CFrame.new(-DOOR_W / 2, F, -HD + T / 2)
	local width, height = DOOR_W - 0.1, DOOR_H - 0.1 -- a hair of play inside the frame
	local face = -(DOOR.Thickness / 2) -- the outer (street side) face is toward -Z
	local function put(
		shape: Enum.PartType,
		size: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		mat: Enum.Material?
	): Part
		return B.part(shape, size, hinge * CFrame.new(x, y, z), color, mat)
	end
	local plank = width / DOOR.Planks
	for i = 1, DOOR.Planks do
		local tone = if i % 2 == 0 then WOOD else WOOD_LIGHT
		local size = Vector3.new(plank - 0.04, height, DOOR.Thickness)
		put(Block, size, (i - 0.5) * plank, height / 2, 0, tone, Enum.Material.Wood)
	end
	for _, y in { DOOR.BraceInset, height - DOOR.BraceInset } do
		put(
			Block,
			Vector3.new(width, 0.5, 0.2),
			width / 2,
			y,
			face - 0.1,
			WOOD_DARK,
			Enum.Material.Wood
		)
	end
	for _, side in { -1, 1 } do -- a brass knob on each face
		local z = side * (DOOR.Thickness / 2 + 0.2)
		put(
			Ball,
			Vector3.one * DOOR.KnobSize,
			width - 0.6,
			DOOR.KnobHeight,
			z,
			BRASS,
			Enum.Material.Metal
		)
	end
	local ring = DOOR.WreathSize
	local wreath = put(Cylinder, Vector3.new(0.3, ring, ring), 0, 0, 0, BlobmasParts.PINE)
	wreath.CFrame = hinge
		* CFrame.new(width / 2, DOOR.WreathHeight, face - 0.15)
		* CFrame.Angles(0, math.rad(90), 0)
	B.bulb(
		hinge * CFrame.new(width / 2, DOOR.WreathHeight - ring / 2, face - 0.4),
		BlobmasParts.RED,
		0.5
	)
	door.WorldPivot = hinge
	CollectionService:AddTag(door, DOOR_TAG)
	door.Parent = model

	-- The frame's lintel stays put, so it is not part of the door model.
	BlobmasParts.makeBuilder(model).part(
		Block,
		Vector3.new(DOOR_W + 1.2, 0.4, T + 0.3),
		base * CFrame.new(0, F + DOOR_H + 0.2, -HD + T / 2),
		WOOD_DARK,
		Enum.Material.Wood
	)
end

-- A see-through Seat whose top surface is `top` (the sitter faces its -Z).
function VillageInteriors.seat(model: Model, top: CFrame, size: Vector3)
	local seat = Instance.new("Seat")
	seat.Anchored, seat.CanCollide, seat.CanQuery, seat.CanTouch = true, false, false, true
	seat.Transparency = 1
	seat.Size = size
	seat.CFrame = top * CFrame.new(0, -size.Y / 2, 0)
	seat.Parent = model
end

-- Dresses the home's stone fireplace (built in VillageHomes): hearth stone, mantel, stockings,
-- fire, embers, a flickering warm light and a crackle you only hear nearby.
function VillageInteriors.addHearth(model: Model, base: CFrame)
	local B = BlobmasParts.makeBuilder(model)
	local wall = HD - T -- the room's back wall face
	local function put(
		size: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		mat: Enum.Material?
	): Part
		local cf = base * CFrame.new(VillageHomesLayout.HEARTH_X + x, F + y, wall + z)
		return B.part(Block, size, cf, color, mat)
	end
	put(Vector3.new(6.4, 0.3, 2.4), 0, 0.15, -2.8, STONE, Enum.Material.Slate)
	put(Vector3.new(6.4, 0.4, 2.2), 0, 3.4, -1.7, WOOD_DARK, Enum.Material.Wood)
	for i, color in { BlobmasParts.RED, BlobmasParts.PINE, BlobmasParts.GOLD } do
		local x = (i - 2) * 1.8
		put(Vector3.new(0.6, 1.3, 0.3), x, 2.55, -2.95, color, Enum.Material.Fabric)
		put(Vector3.new(0.9, 0.45, 0.3), x + 0.15, 1.95, -2.95, color, Enum.Material.Fabric)
		put(Vector3.new(0.7, 0.3, 0.35), x, 3.05, -2.95, BlobmasParts.WHITE, Enum.Material.Fabric)
	end

	local anchor = put(Vector3.one * 0.5, 0, 0.7, -2, EMBER)
	anchor.Transparency = 1
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = HEARTH.FireSize, HEARTH.FireHeat
	fire.Color, fire.SecondaryColor = EMBER, FIRE_EDGE
	fire.Parent = anchor
	local embers = Instance.new("ParticleEmitter")
	embers.Rate, embers.Lifetime, embers.Speed = HEARTH.EmberRate, EMBER_LIFETIME, EMBER_SPEED
	embers.SpreadAngle, embers.EmissionDirection = EMBER_SPREAD, Enum.NormalId.Top
	embers.LightEmission, embers.Color = 1, ColorSequence.new(EMBER)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, EMBER_SIZE),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness =
		HEARTH.LightColor, HEARTH.LightRange, HEARTH.LightBrightness
	light.Parent = anchor
	local crackle = Instance.new("Sound")
	crackle.SoundId = "rbxassetid://" .. Config.Season.Ambience.SoundIds.Fireplace
	crackle.Looped, crackle.Volume = true, HEARTH.CrackleVolume
	crackle.RollOffMode = Enum.RollOffMode.InverseTapered
	crackle.RollOffMinDistance = HEARTH.CrackleMinDistance
	crackle.RollOffMaxDistance = HEARTH.CrackleMaxDistance
	crackle.Parent = anchor
	CollectionService:AddTag(anchor, HEARTH_TAG)
end

type Door = {
	model: Model,
	closed: CFrame,
	center: Vector3,
	angle: NumberValue,
	isOpen: boolean,
	tween: Tween?,
}
type Hearth = {
	anchor: BasePart,
	fire: Fire,
	embers: ParticleEmitter,
	light: PointLight,
	crackle: Sound,
	phase: number,
	active: boolean,
}

local function collectDoors(folder: Folder): { Door }
	local doors: { Door } = {}
	for _, inst in CollectionService:GetTagged(DOOR_TAG) do
		if inst:IsA("Model") and inst:IsDescendantOf(folder) then
			local closed = inst:GetPivot()
			local angle = Instance.new("NumberValue")
			angle.Changed:Connect(function(value: number)
				inst:PivotTo(closed * CFrame.Angles(0, -value, 0)) -- -Y swings the free edge in (+Z)
			end)
			table.insert(doors, {
				model = inst,
				closed = closed,
				center = closed:PointToWorldSpace(Vector3.new(DOOR_W / 2, DOOR_H / 2, 0)),
				angle = angle,
				isOpen = false,
				tween = nil,
			})
		end
	end
	return doors
end

local function collectHearths(folder: Folder): { Hearth }
	local hearths: { Hearth } = {}
	for _, inst in CollectionService:GetTagged(HEARTH_TAG) do
		local fire = inst:FindFirstChildOfClass("Fire")
		local embers = inst:FindFirstChildOfClass("ParticleEmitter")
		local light = inst:FindFirstChildOfClass("PointLight")
		local crackle = inst:FindFirstChildOfClass("Sound")
		if
			inst:IsA("BasePart")
			and inst:IsDescendantOf(folder)
			and fire
			and embers
			and light
			and crackle
		then
			table.insert(hearths, {
				anchor = inst,
				fire = fire,
				embers = embers,
				light = light,
				crackle = crackle,
				phase = #hearths * PHASE_STEP,
				active = true, -- the first pass switches it off if the camera is far
			})
		end
	end
	return hearths
end

local function swing(door: Door, open: boolean)
	door.isOpen = open
	if door.tween then
		door.tween:Cancel()
	end
	local info = TweenInfo.new(DOOR.TweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	local tween =
		TweenService:Create(door.angle, info, { Value = if open then OPEN_RADIANS else 0 })
	door.tween = tween
	tween:Play()
end

-- Call after VillageHomes.build(folder, ground). The loop stops when `folder` is destroyed.
function VillageInteriors.start(folder: Folder)
	local doors, hearths = collectDoors(folder), collectHearths(folder)
	local player = Players.LocalPlayer
	local clock, accum, grouped = 0, math.huge, false

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		accum += dt
		if accum >= 1 / CFG.CheckHz then
			accum = 0
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				for _, door in doors do
					local distance = (root.Position - door.center).Magnitude
					local want = VillageInteriorsMath.shouldOpen(
						distance,
						door.isOpen,
						DOOR.OpenRange,
						DOOR.CloseRange
					)
					if want ~= door.isOpen then
						swing(door, want)
					end
				end
			end
		end

		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if not grouped then -- SoundFx makes the SFX group in Init; the crackle waits for it
			local group = SoundFx.SfxGroup()
			if group then
				grouped = true
				for _, hearth in hearths do
					hearth.crackle.SoundGroup = group
				end
			end
		end
		local camPos = camera.CFrame.Position
		for _, hearth in hearths do
			local near = (hearth.anchor.Position - camPos).Magnitude <= CFG.CullDistance
			if near ~= hearth.active then
				hearth.active = near
				hearth.fire.Enabled, hearth.embers.Enabled, hearth.light.Enabled = near, near, near
			end
			if near then
				local wave = VillageInteriorsMath.flicker(
					clock,
					hearth.phase,
					HEARTH.FlickerHz,
					HEARTH.FlickerAmount
				)
				hearth.light.Brightness = HEARTH.LightBrightness * wave
			end
			if near and grouped and not hearth.crackle.IsPlaying then
				hearth.crackle:Play()
			elseif not near and hearth.crackle.IsPlaying then
				hearth.crackle:Stop()
			end
		end
	end)

	folder.Destroying:Connect(function()
		connection:Disconnect()
		for _, door in doors do
			if door.tween then
				door.tween:Cancel()
			end
			door.angle:Destroy()
		end
	end)
end

return VillageInteriors
