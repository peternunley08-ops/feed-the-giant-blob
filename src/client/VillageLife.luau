--!strict
-- Blobmas Village ambience: twinkle, smoke, villagers, pond ice, fire warmth (issue #132).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobmasParts = require(script.Parent.BlobmasParts)
local ChristmasVillage = require(script.Parent.ChristmasVillage)
local Config = require(ReplicatedStorage.Shared.Config)
local ChristmasVillageLayout = require(ReplicatedStorage.Shared.ChristmasVillageLayout)
local VillageLifeMath = require(ReplicatedStorage.Shared.VillageLifeMath)
local ViewMath = require(ReplicatedStorage.Shared.ViewMath)

type VillageLifeParts = ChristmasVillage.VillageLifeParts

type WalkVillager = {
	kind: "walk",
	body: Part,
	eyes: { Part },
	scarf: Part,
	route: VillageLifeMath.Route,
	timeOffset: number,
	lastSitting: boolean?,
}

type SkateVillager = {
	kind: "skate",
	body: Part,
	eyes: { Part },
	scarf: Part,
	timeOffset: number,
}

type Villager = WalkVillager | SkateVillager

local SNOW = BlobmasParts.SNOW
local COAL = BlobmasParts.COAL
local BULBS = BlobmasParts.BULBS
local UPRIGHT = BlobmasParts.UPRIGHT

local POND_ICE_SURFACE_Y = 0.42
local POND_RIM_RADIUS = 6.6 -- snow rim disc is 13 studs across (ChristmasVillage pond)
local PLAZA_HALF = 28 -- snow square is 56 x 56 (ChristmasVillage)
local PLAZA_SURFACE_Y = 0.355 -- top of the 0.35-thick square centred at y = 0.18
local WARM_FIRE = Color3.fromRGB(255, 235, 210)
local EYE_OFFSETS = { -0.22, 0.22 }
local STAND_SIZE = Vector3.new(1.15, 1.05, 1.15)
local SIT_SIZE = Vector3.new(1.2, 0.85, 1.2)
local TWINKLE_TURNS = 3 -- each frame recolors every third bulb; the twinkle is slow enough

local VillageLife = {}

local function flatGround(pos: Vector3): Vector3
	return Vector3.new(pos.X, 0, pos.Z)
end

local function legSeconds(from: Vector3, to: Vector3, speed: number): number
	return (flatGround(to) - flatGround(from)).Magnitude / speed
end

local function makeRoute(
	waypoints: { Vector3 },
	pauses: { number },
	speed: number
): VillageLifeMath.Route
	local n = #waypoints
	local legs: { number } = {}
	local pauseDurations: { number } = {}
	for i = 1, n do
		local toIdx = i % n + 1
		table.insert(legs, legSeconds(waypoints[i], waypoints[toIdx], speed))
		table.insert(pauseDurations, pauses[i] or 0)
	end
	return {
		waypoints = waypoints,
		legDurations = legs,
		pauseDurations = pauseDurations,
	}
end

local function decorPart(parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function attachSnowBlob(parent: Instance, scarfColor: Color3): (Part, { Part }, Part)
	local body = decorPart(parent)
	body.Shape = Enum.PartType.Ball
	body.Size = STAND_SIZE
	body.Color = SNOW
	body.Material = Enum.Material.Snow

	local eyes: { Part } = {}
	for _, x in EYE_OFFSETS do
		local eye = decorPart(parent)
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.22, 0.26, 0.18)
		eye.Color = COAL
		eye.Material = Enum.Material.SmoothPlastic
		table.insert(eyes, eye)
		eye.CFrame = body.CFrame * CFrame.new(x, 0.18, -0.42)
	end

	local scarf = decorPart(parent)
	scarf.Shape = Enum.PartType.Cylinder
	scarf.Size = Vector3.new(0.22, 0.72, 0.72)
	scarf.Color = scarfColor
	scarf.Material = Enum.Material.SmoothPlastic
	scarf.CFrame = body.CFrame * CFrame.new(0, -0.05, -0.38) * UPRIGHT

	return body, eyes, scarf
end

local function poseVillager(
	body: Part,
	eyes: { Part },
	scarf: Part,
	pos: Vector3,
	yaw: number,
	sitting: boolean,
	waddleT: number,
	lastSitting: boolean?
): boolean
	local bounce = if sitting then 0 else math.sin(waddleT * 9) * 0.07
	local height = if sitting then 0.42 else 0.58 + bounce
	local size = if sitting then SIT_SIZE else STAND_SIZE
	if lastSitting ~= sitting then
		body.Size = size
	end
	body.CFrame = CFrame.new(pos.X, pos.Y + height, pos.Z) * CFrame.Angles(0, yaw, 0)
	for i, x in ipairs(EYE_OFFSETS) do
		eyes[i].CFrame = body.CFrame * CFrame.new(x, 0.18, -0.42)
	end
	scarf.CFrame = body.CFrame * CFrame.new(0, -0.05, -0.38) * UPRIGHT
	return sitting
end

local function stepOutFromDoor(door: Vector3, cottageYaw: number, studs: number): Vector3
	local awayFromCenter = CFrame.Angles(0, cottageYaw, 0).LookVector
	return flatGround(door + awayFromCenter * studs)
end

local function buildVillagers(
	parts: VillageLifeParts,
	cfg: typeof(Config.Season.Village)
): { Villager }
	local rng = Random.new(cfg.Seed + 132)
	local villagersFolder = Instance.new("Folder")
	villagersFolder.Name = "Villagers"
	villagersFolder.Parent = parts.villageFolder

	local doors = parts.doors
	local center = flatGround(parts.center)
	local fire = flatGround(parts.firePit)
	local pond = flatGround(parts.pondCenter)
	local speed = cfg.VillagerWalkSpeed
	local specs: { Villager } = {}

	local slots = ChristmasVillageLayout.cottageSlots(parts.center)
	local treeVisit = center + Vector3.new(9, 0, 0)
	local fireVisit = fire + (center - fire).Unit * 4.5
	local pondVisit = pond + (center - pond).Unit * 5.5

	local function walkVillager(waypoints: { Vector3 }, pauses: { number })
		local body, eyes, scarf = attachSnowBlob(villagersFolder, BULBS[rng:NextInteger(1, #BULBS)])
		table.insert(specs, {
			kind = "walk",
			body = body,
			eyes = eyes,
			scarf = scarf,
			route = makeRoute(waypoints, pauses, speed),
			timeOffset = rng:NextNumber(0, 12),
			lastSitting = nil,
		})
	end

	local d1 = flatGround(doors[1])
	local d2 = flatGround(doors[2])
	local d3 = flatGround(doors[3])
	local d4 = flatGround(doors[4])

	walkVillager({ stepOutFromDoor(d1, slots[1].yaw, 5), treeVisit, fireVisit }, { 0, 0, 3 })
	walkVillager({ stepOutFromDoor(d2, slots[2].yaw, 5), treeVisit }, { 0, 1.5 })
	walkVillager({ stepOutFromDoor(d3, slots[3].yaw, 5), pondVisit, treeVisit }, { 0, 2.5, 0 })
	walkVillager({ stepOutFromDoor(d4, slots[4].yaw, 5), fireVisit, treeVisit }, { 0, 3, 0 })

	local body, eyes, scarf = attachSnowBlob(villagersFolder, BULBS[rng:NextInteger(1, #BULBS)])
	table.insert(specs, {
		kind = "skate",
		body = body,
		eyes = eyes,
		scarf = scarf,
		timeOffset = rng:NextNumber(0, cfg.VillagerSkatePeriod),
	})

	return specs
end

local function clearWarmTint(warmTint: ColorCorrectionEffect)
	if not warmTint.Enabled then
		return
	end
	warmTint.Enabled = false
	warmTint.TintColor = Color3.new(1, 1, 1)
	warmTint.Brightness = 0
	warmTint.Saturation = 0
end

function VillageLife.start(parts: VillageLifeParts)
	if parts.villageFolder:GetAttribute("VillageLifeStarted") then
		return
	end
	parts.villageFolder:SetAttribute("VillageLifeStarted", true)

	local cfg = Config.Season.Village
	local bulbBaseColors: { Color3 } = {}
	local reach = 0 -- studs from the center to the farthest bulb
	for _, b in parts.bulbs do
		table.insert(bulbBaseColors, b.Color)
		reach = math.max(reach, (b.Position - parts.center).Magnitude)
	end

	local props = PhysicalProperties.new(
		cfg.PondFriction,
		cfg.PondFriction,
		0.2,
		cfg.PondFrictionWeight,
		cfg.PondFrictionWeight
	)
	parts.pondIce.CustomPhysicalProperties = props

	local warmTint = Instance.new("ColorCorrectionEffect")
	warmTint.Name = "BlobmasVillageFireWarm"
	clearWarmTint(warmTint)
	warmTint.Contrast = 0
	warmTint.Parent = Lighting

	local smokeEnabled: { boolean } = {}
	for i, smoke in parts.chimneySmokes do
		smokeEnabled[i] = smoke.Enabled
	end

	-- Fire crackle: a looped 3D sound that fades out at the warm-glow radius.
	local crackleAnchor = Instance.new("Part")
	crackleAnchor.Name = "FireCrackle"
	crackleAnchor.Anchored = true
	crackleAnchor.CanCollide = false
	crackleAnchor.CanQuery = false
	crackleAnchor.CanTouch = false
	crackleAnchor.Transparency = 1
	crackleAnchor.Size = Vector3.new(1, 1, 1)
	crackleAnchor.Position = parts.firePit + Vector3.new(0, 1, 0)
	local crackle = Instance.new("Sound")
	crackle.SoundId = "rbxassetid://" .. tostring(Config.Season.Ambience.SoundIds.Fireplace)
	crackle.Volume = cfg.FireCrackleVolume
	crackle.Looped = true
	crackle.RollOffMode = Enum.RollOffMode.InverseTapered
	crackle.RollOffMinDistance = 4
	crackle.RollOffMaxDistance = cfg.FireWarmRadius
	crackle.Parent = crackleAnchor
	crackleAnchor.Parent = parts.villageFolder
	crackle:Play()

	local villagers = buildVillagers(parts, cfg)
	local pondFlat = flatGround(parts.pondCenter)
	local plazaFlat = flatGround(parts.center)
	local clock = 0
	local turn = 0
	local villageNear = true

	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local camPos = cam.CFrame.Position
		local nearVillage = (flatGround(camPos) - flatGround(parts.center)).Magnitude
			<= cfg.SleepDistance
		if not nearVillage then
			clearWarmTint(warmTint)
			if villageNear then
				for i, smoke in parts.chimneySmokes do
					smokeEnabled[i] = smoke.Enabled
					smoke.Enabled = false
				end
			end
			villageNear = false
			return
		end
		if not villageNear then
			for i, smoke in parts.chimneySmokes do
				smoke.Enabled = smokeEnabled[i]
			end
		end
		villageNear = true
		-- The first frame always runs: it is what puts the villagers in the village.
		if turn > 0 and not ViewMath.sees(ViewMath.of(cam), parts.center, reach) then
			clearWarmTint(warmTint) -- a respawn can jump straight from the fire to here
			return
		end

		local bulbCount = #parts.bulbs
		turn = turn % TWINKLE_TURNS + 1
		for i = turn, bulbCount, TWINKLE_TURNS do
			local wave = VillageLifeMath.twinkleWave(
				i,
				bulbCount,
				clock,
				cfg.TwinkleSpeed,
				cfg.TwinkleSpacing
			)
			parts.bulbs[i].Color = bulbBaseColors[i]:Lerp(Color3.new(1, 1, 1), 1 - wave)
		end

		for i, smoke in parts.chimneySmokes do
			local pulse = 0.5 + 0.5 * math.sin(clock * cfg.SmokePulseSpeed + i * 1.7)
			smoke.Rate = cfg.SmokeRateMin + (cfg.SmokeRateMax - cfg.SmokeRateMin) * pulse
		end

		for _, villager in villagers do
			local t = clock + villager.timeOffset
			if villager.kind == "walk" then
				local pos, yaw, sitting = VillageLifeMath.routePositionAtTime(villager.route, t)
				-- Walkers crossing the pond (ice and its snow rim) ride on the surface, not in it.
				local flatPos = flatGround(pos)
				local fromPlaza = flatPos - plazaFlat
				if (flatPos - pondFlat).Magnitude <= POND_RIM_RADIUS then
					pos = Vector3.new(pos.X, POND_ICE_SURFACE_Y, pos.Z)
				elseif
					math.abs(fromPlaza.X) <= PLAZA_HALF and math.abs(fromPlaza.Z) <= PLAZA_HALF
				then
					-- On the snow square, stand on its top instead of the grass under it.
					pos = Vector3.new(pos.X, PLAZA_SURFACE_Y, pos.Z)
				end
				villager.lastSitting = poseVillager(
					villager.body,
					villager.eyes,
					villager.scarf,
					pos,
					yaw,
					sitting,
					t,
					villager.lastSitting
				)
			else
				local pos, yaw = VillageLifeMath.circlePositionAtTime(
					parts.pondCenter,
					cfg.VillagerSkateRadius,
					t,
					cfg.VillagerSkatePeriod
				)
				pos = Vector3.new(pos.X, POND_ICE_SURFACE_Y, pos.Z)
				poseVillager(
					villager.body,
					villager.eyes,
					villager.scarf,
					pos,
					yaw,
					false,
					t,
					false
				)
			end
		end

		local fireDist = (flatGround(camPos) - flatGround(parts.firePit)).Magnitude
		local warm = math.clamp(1 - fireDist / cfg.FireWarmRadius, 0, 1)
		if warm <= 0 then
			clearWarmTint(warmTint)
		else
			warmTint.Enabled = true
			warmTint.TintColor = Color3.new(1, 1, 1):Lerp(WARM_FIRE, warm)
			warmTint.Brightness = warm * 0.06
			warmTint.Saturation = warm * cfg.FireWarmStrength
		end
	end)

	local function teardown()
		heartbeat:Disconnect()
		if warmTint.Parent then
			clearWarmTint(warmTint)
			warmTint:Destroy()
		end
	end

	parts.villageFolder.Destroying:Connect(teardown)
	parts.villageFolder.AncestryChanged:Connect(function()
		if not parts.villageFolder:IsDescendantOf(game) then
			teardown()
		end
	end)
end

return VillageLife
