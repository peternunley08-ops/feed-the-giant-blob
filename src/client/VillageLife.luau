--!strict
-- Blobmas Village ambience: twinkle, smoke, villagers, pond ice, fire warmth (issue #132).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobmasParts = require(script.Parent.BlobmasParts)
local ChristmasVillage = require(script.Parent.ChristmasVillage)
local Config = require(ReplicatedStorage.Shared.Config)
local VillageLifeMath = require(ReplicatedStorage.Shared.VillageLifeMath)

type VillageLifeParts = ChristmasVillage.VillageLifeParts

type WalkVillager = {
	kind: "walk",
	body: Part,
	eyes: { Part },
	scarf: Part,
	route: VillageLifeMath.Route,
	timeOffset: number,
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
	body.Size = Vector3.new(1.15, 1.05, 1.15)
	body.Color = SNOW
	body.Material = Enum.Material.Snow

	local eyes: { Part } = {}
	for _, x in { -0.22, 0.22 } do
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
	waddleT: number
)
	local bounce = if sitting then 0 else math.sin(waddleT * 9) * 0.07
	local height = if sitting then 0.42 else 0.58 + bounce
	local size = if sitting then Vector3.new(1.2, 0.85, 1.2) else Vector3.new(1.15, 1.05, 1.15)
	body.Size = size
	body.CFrame = CFrame.new(pos.X, height, pos.Z) * CFrame.Angles(0, yaw, 0)
	for i, x in { -0.22, 0.22 } do
		eyes[i].CFrame = body.CFrame * CFrame.new(x, 0.18, -0.42)
	end
	scarf.CFrame = body.CFrame * CFrame.new(0, -0.05, -0.38) * UPRIGHT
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
	local tree = flatGround(parts.tree)
	local fire = flatGround(parts.firePit)
	local pond = flatGround(parts.pondCenter)
	local speed = cfg.VillagerWalkSpeed
	local specs: { Villager } = {}

	local function walkVillager(waypoints: { Vector3 }, pauses: { number })
		local body, eyes, scarf = attachSnowBlob(villagersFolder, BULBS[rng:NextInteger(1, #BULBS)])
		table.insert(specs, {
			kind = "walk",
			body = body,
			eyes = eyes,
			scarf = scarf,
			route = makeRoute(waypoints, pauses, speed),
			timeOffset = rng:NextNumber(0, 12),
		})
	end

	local d1 = flatGround(doors[1])
	local d2 = flatGround(doors[2])
	local d3 = flatGround(doors[3])
	local d4 = flatGround(doors[4])

	walkVillager({ d1, tree, fire }, { 0, 0, 3 })
	walkVillager({ d2, tree }, { 0, 1.5 })
	walkVillager({ d3, pond, tree }, { 0, 2.5, 0 })
	walkVillager({ d4, fire, tree }, { 0, 3, 0 })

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

function VillageLife.start(parts: VillageLifeParts)
	local cfg = Config.Season.Village
	local bulbBaseColors: { Color3 } = {}
	for _, b in parts.bulbs do
		table.insert(bulbBaseColors, b.Color)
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
	warmTint.Enabled = true
	warmTint.TintColor = Color3.fromRGB(255, 235, 210)
	warmTint.Brightness = 0
	warmTint.Saturation = 0
	warmTint.Contrast = 0
	warmTint.Parent = Lighting

	local villagers = buildVillagers(parts, cfg)
	local clock = 0

	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local camPos = cam.CFrame.Position
		if (flatGround(camPos) - flatGround(parts.center)).Magnitude > cfg.SleepDistance then
			warmTint.Brightness = 0
			warmTint.Saturation = 0
			return
		end

		local bulbCount = #parts.bulbs
		for i, bulb in parts.bulbs do
			local wave = VillageLifeMath.twinkleWave(
				i,
				bulbCount,
				clock,
				cfg.TwinkleSpeed,
				cfg.TwinkleSpacing
			)
			local base = bulbBaseColors[i]
			local tinted = base:Lerp(Color3.new(1, 1, 1), 1 - wave)
			bulb.Color = tinted
		end

		for i, smoke in parts.chimneySmokes do
			local pulse = 0.5 + 0.5 * math.sin(clock * cfg.SmokePulseSpeed + i * 1.7)
			smoke.Rate = cfg.SmokeRateMin + (cfg.SmokeRateMax - cfg.SmokeRateMin) * pulse
		end

		for _, villager in villagers do
			local t = clock + villager.timeOffset
			if villager.kind == "walk" then
				local pos, yaw, sitting = VillageLifeMath.routePositionAtTime(villager.route, t)
				poseVillager(villager.body, villager.eyes, villager.scarf, pos, yaw, sitting, t)
			else
				local pos, yaw = VillageLifeMath.circlePositionAtTime(
					parts.pondCenter,
					cfg.VillagerSkateRadius,
					t,
					cfg.VillagerSkatePeriod
				)
				poseVillager(villager.body, villager.eyes, villager.scarf, pos, yaw, false, t)
			end
		end

		local fireDist = (flatGround(camPos) - flatGround(parts.firePit)).Magnitude
		local warm = math.clamp(1 - fireDist / cfg.FireWarmRadius, 0, 1)
		warmTint.Brightness = warm * 0.06
		warmTint.Saturation = warm * cfg.FireWarmStrength
	end)
end

return VillageLife
