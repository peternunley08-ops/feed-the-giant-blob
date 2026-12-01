--!strict
-- Winter sky (issue #178): a synced dusk-to-night cycle with stars and an aurora, a ring of
-- snowy block mountains past the map edge, a snowbank at the edge, and snow flurries.
-- Cosmetic only and built on each client. Every timer reads server time, so all players see
-- the same sky and the same flurry.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobmasParts = require(script.Parent.BlobmasParts)

local SKY = Config.Season.Sky

local GROUND_HALF = 280 -- Map.Ground is 560 wide.
local ROCK = Color3.fromRGB(96, 104, 122)
local ROCK_DARK = Color3.fromRGB(74, 80, 98)
local AURORA = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 255, 170)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 210, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(175, 110, 255)),
})

local WinterSky = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- 0 at midday, 1 at the darkest point of the night. Same value on every client.
local function darkness(now: number): number
	local phase = (now % SKY.CycleSeconds) / SKY.CycleSeconds
	return (1 - math.cos(phase * 2 * math.pi)) / 2
end

-- 0 outside a flurry, ramping to 1 and back over FlurryRampSeconds at each end.
local function flurryStrength(now: number): number
	local t = now % SKY.FlurryEverySeconds
	if t >= SKY.FlurrySeconds then
		return 0
	end
	local ramp = SKY.FlurryRampSeconds
	return math.clamp(math.min(t, SKY.FlurrySeconds - t) / ramp, 0, 1)
end

local function buildMountains(B: BlobmasParts.Builder)
	local rng = Random.new(SKY.Seed)
	local rings = {
		{ radius = SKY.MountainRadius, count = SKY.MountainCount, height = 1 },
		{ radius = SKY.MountainRadius * 1.6, count = SKY.MountainCount, height = 1.3 },
	}
	for _, ring in rings do
		for i = 0, ring.count - 1 do
			local angle = (i + rng:NextNumber(-0.3, 0.3)) / ring.count * 2 * math.pi
			local r = ring.radius + rng:NextNumber(-30, 50)
			local at = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			local width = rng:NextNumber(80, 130) * ring.height
			local height = rng:NextNumber(55, 110) * ring.height
			local tiers = 6
			local tierH = height / tiers
			local yaw = rng:NextNumber(0, math.pi)
			for k = 1, tiers do
				local w = width * (1 - (k - 1) / (tiers + 0.6))
				local snowy = k > tiers - 3
				B.part(
					BlobmasParts.Block,
					Vector3.new(w, tierH, w * rng:NextNumber(0.75, 1)),
					CFrame.new(at + Vector3.new(0, (k - 0.5) * tierH - 2, 0))
						* CFrame.Angles(0, yaw + rng:NextNumber(-0.25, 0.25), 0),
					if snowy then BlobmasParts.SNOW elseif k % 2 == 0 then ROCK else ROCK_DARK,
					if snowy then Enum.Material.Snow else Enum.Material.Slate
				)
			end
		end
	end
end

local function buildEdge(B: BlobmasParts.Builder)
	-- A snow plain to the horizon, just below Map.Ground so the two never z-fight.
	B.part(
		BlobmasParts.Block,
		Vector3.new(2400, 2, 2400),
		CFrame.new(0, -1.25, 0),
		BlobmasParts.SNOW,
		Enum.Material.Snow
	)
	-- A soft snowbank and an invisible wall on each edge, so nobody walks off the map.
	for side = 0, 3 do
		local rot = CFrame.Angles(0, side * math.pi / 2, 0)
		B.part(
			BlobmasParts.Cylinder,
			Vector3.new(GROUND_HALF * 2 + 8, 7, 7),
			rot * CFrame.new(0, 0.5, GROUND_HALF + 1),
			BlobmasParts.SNOW,
			Enum.Material.Snow
		)
		local wall = B.part(
			BlobmasParts.Block,
			Vector3.new(GROUND_HALF * 2 + 8, 66, 2),
			rot * CFrame.new(0, 27, GROUND_HALF), -- straddles the ground edge and dips below it, so no gap to fall through
			BlobmasParts.WHITE
		)
		wall.Transparency = 1
		wall.CanCollide = true
	end
end

local function buildAurora(folder: Folder): { Beam }
	local anchor = Instance.new("Part")
	anchor.Name = "AuroraAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(0, 0, 0)
	anchor.Parent = folder
	local beams: { Beam } = {}
	for i = 0, 3 do
		local z = 420 + i * 70
		local y = 240 + i * 35
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(-700, y, z + i * 40)
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(700, y + 40, z - i * 30)
		a1.Parent = anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Color = AURORA
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Segments = 40
		beam.Width0, beam.Width1 = 90 + i * 20, 150 - i * 15
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.45),
			NumberSequenceKeypoint.new(0.7, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Enabled = false
		beam.Parent = anchor
		table.insert(beams, beam)
	end
	return beams
end

local function makeFlurry(folder: Folder): (BasePart, ParticleEmitter)
	local cloud = Instance.new("Part")
	cloud.Name = "FlurryCloud"
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.Transparency = 1
	cloud.Size = Vector3.new(180, 1, 180)
	cloud.Parent = folder
	local snow = Instance.new("ParticleEmitter")
	snow.Color = ColorSequence.new(BlobmasParts.WHITE)
	snow.LightEmission = 0.35
	snow.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 0.55),
	})
	snow.Lifetime = NumberRange.new(4, 5.5)
	snow.Speed = NumberRange.new(12, 18)
	snow.Acceleration = Vector3.new(16, -3, 7)
	snow.SpreadAngle = Vector2.new(25, 25)
	snow.RotSpeed = NumberRange.new(-90, 90)
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Rate = 0
	snow.Parent = cloud
	return cloud, snow
end

local function makeLighting(): Atmosphere
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Color = Color3.fromRGB(199, 215, 235)
	atmosphere.Decay = Color3.fromRGB(106, 112, 150)
	atmosphere.Glare = 0.4
	atmosphere.Offset = 0.15
	atmosphere.Parent = Lighting
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "WinterBloom"
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 0.95
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "WinterRays"
	rays.Intensity = 0.05
	rays.Spread = 0.6
	rays.Parent = Lighting
	return atmosphere
end

function WinterSky.start(decorFolder: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "WinterSky"
	folder.Parent = decorFolder
	local B = BlobmasParts.makeBuilder(folder)
	buildEdge(B)
	buildMountains(B)
	local beams = buildAurora(folder)
	local cloud, flurry = makeFlurry(folder)
	local atmosphere = makeLighting()

	local nightAmbient = Color3.fromRGB(70, 82, 125)
	local nightOutdoor = Color3.fromRGB(100, 112, 160)
	local dayAmbient = Color3.fromRGB(120, 120, 130)
	local dayOutdoor = Color3.fromRGB(135, 135, 140)

	local accum = math.huge
	RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if camera then
			cloud.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(-30, 45, -15))
		end
		accum += dt
		if accum < SKY.UpdateSeconds then
			return
		end
		accum = 0
		local now = workspace:GetServerTimeNow()
		local d = darkness(now)
		local f = flurryStrength(now)
		Lighting.ClockTime = lerp(SKY.DayClock, SKY.NightClock, d)
		Lighting.Brightness = lerp(2, 1.1, d)
		Lighting.Ambient = dayAmbient:Lerp(nightAmbient, d)
		Lighting.OutdoorAmbient = dayOutdoor:Lerp(nightOutdoor, d)
		atmosphere.Density = lerp(0.28, 0.36, d) + 0.18 * f
		atmosphere.Haze = lerp(1.4, 2, d) + 1.2 * f
		flurry.Rate = SKY.FlurrySnowPerSecond * f
		-- The aurora fades in once the sky is mostly dark and ripples slowly.
		local glow = math.clamp((d - 0.55) / 0.45, 0, 1)
		for i, beam in beams do
			beam.Enabled = glow > 0
			beam.Brightness = 3 * glow
			beam.CurveSize0 = 120 * math.sin(now * 0.07 + i)
			beam.CurveSize1 = -120 * math.cos(now * 0.05 + i * 1.7)
		end
	end)
end

return WinterSky
