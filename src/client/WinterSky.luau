--!strict
-- Winter sky (issues #178, #206): five synced weather moods (Config.Season.Sky.Moods) with stars
-- and an aurora, a ring of snowy block mountains past the map edge, a snowbank at the edge, and
-- snow. Cosmetic only and built on each client. Every timer reads server time, so all players
-- see the same sky.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobmasParts = require(script.Parent.BlobmasParts)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SkyMoods = require(ReplicatedStorage.Shared.SkyMoods)

local SKY = Config.Season.Sky
local EDGE = SKY.Edge
local AURORA_CFG = SKY.Aurora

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

local function buildMountains(B: BlobmasParts.Builder)
	local rng = Random.new(SKY.Seed)
	local tiers = SKY.MountainTiers
	local rings = {
		{ radius = SKY.MountainRadius, count = SKY.MountainCount, height = 1 },
		{
			radius = SKY.MountainRadius * 1.6,
			count = SKY.MountainCount,
			height = SKY.MountainOuterScale,
		},
	}
	for _, ring in rings do
		for i = 0, ring.count - 1 do
			local angle = (i + rng:NextNumber(-0.3, 0.3)) / ring.count * 2 * math.pi
			local r = ring.radius + rng:NextNumber(-30, 50)
			local at = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			local width = rng:NextNumber(80, 130) * ring.height
			local height = rng:NextNumber(SKY.MountainHeightMin, SKY.MountainHeightMax)
				* ring.height
			local tierH = height / tiers
			local yaw = rng:NextNumber(0, math.pi)
			for k = 1, tiers do
				local w = width * (1 - (k - 1) / (tiers + 0.6))
				local snowy = k > tiers - 2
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
	local rng = Random.new(SKY.Seed + 263)
	-- Rolling snowdrifts, a perimeter pine ring and an invisible wall on each edge so the world
	-- ends in a snowy forest border instead of a flat curb.
	for side = 0, 3 do
		local rot = CFrame.Angles(0, side * math.pi / 2, 0)
		local wall = B.part(
			BlobmasParts.Block,
			Vector3.new(GROUND_HALF * 2 + 8, 66, 2),
			rot * CFrame.new(0, 27, GROUND_HALF), -- straddles the ground edge and dips below it, so no gap to fall through
			BlobmasParts.WHITE
		)
		wall.Transparency = 1
		wall.CanCollide = true

		local driftCount = EDGE.DriftCount
		for i = 0, driftCount - 1 do
			local frac = if driftCount > 1 then (i / (driftCount - 1)) * 2 - 1 else 0
			local jitter = if i == 0 or i == driftCount - 1 then 0 else rng:NextNumber(-14, 14)
			local x = frac * EDGE.DriftSpan + jitter
			local length = rng:NextNumber(EDGE.DriftLengthMin, EDGE.DriftLengthMax)
			local height = rng:NextNumber(EDGE.DriftHeightMin, EDGE.DriftHeightMax)
			local depth = rng:NextNumber(EDGE.DriftDepthMin, EDGE.DriftDepthMax)
			local z = GROUND_HALF + EDGE.DriftOffset + rng:NextNumber(-2, 3)
			B.part(
				BlobmasParts.Ball,
				Vector3.new(length, height, depth),
				rot * CFrame.new(x, -1, z),
				BlobmasParts.SNOW,
				Enum.Material.Snow
			)
		end

		local pineCount = EDGE.PineCount
		for i = 0, pineCount - 1 do
			local frac = if pineCount > 1 then (i / (pineCount - 1)) * 2 - 1 else 0
			local jitter = if i == 0 or i == pineCount - 1 then 0 else rng:NextNumber(-14, 14)
			local x = frac * EDGE.PineSpan + jitter
			local z = GROUND_HALF + rng:NextNumber(EDGE.PineOffsetMin, EDGE.PineOffsetMax)
			local scale = rng:NextNumber(EDGE.PineScaleMin, EDGE.PineScaleMax)
			-- Planted into the snow plain (-0.5) so pines never float behind a drift.
			local base = rot * CFrame.new(x, -0.5, z)
			local lowerColor = if i % 2 == 0 then BlobmasParts.PINE else BlobmasParts.PINE_DARK
			local upperColor = if i % 2 == 0 then BlobmasParts.PINE_DARK else BlobmasParts.PINE
			B.disc(base, 0, 4.5 * scale, 11.5 * scale, lowerColor)
			B.disc(base, 3.8 * scale, 3.6 * scale, 7.6 * scale, upperColor)
			B.disc(
				base,
				7.0 * scale,
				0.8 * scale,
				4.6 * scale,
				BlobmasParts.SNOW,
				Enum.Material.Snow
			)
		end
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
		beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = AURORA_CFG.TextureSpeedBase + i * AURORA_CFG.TextureSpeedStep
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Segments = 40
		beam.Width0 = AURORA_CFG.Width0Base + i * AURORA_CFG.Width0Step
		beam.Width1 = AURORA_CFG.Width1Base + i * AURORA_CFG.Width1Step
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, AURORA_CFG.EdgeTransparency),
			NumberSequenceKeypoint.new(0.5, AURORA_CFG.CenterTransparency),
			NumberSequenceKeypoint.new(0.8, AURORA_CFG.EdgeTransparency),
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

type Effects = {
	atmosphere: Atmosphere,
	bloom: BloomEffect,
	rays: SunRaysEffect,
	tone: ColorCorrectionEffect,
}

-- Each mood sets the numbers every update; only the fixed look is set here.
local function makeLighting(): Effects
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Glare = 0.4
	atmosphere.Offset = 0.15
	Lighting.ShadowSoftness = 0.35
	atmosphere.Parent = Lighting
	-- Replace any pre-existing Sky from the place file so a purple skybox cannot bleed through.
	for _, child in Lighting:GetChildren() do
		if child:IsA("Sky") then
			child:Destroy()
		end
	end
	local sky = Instance.new("Sky")
	sky.Name = "WinterSkyBox"
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Color = SKY.CloudColor
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "WinterBloom"
	bloom.Size = 24
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "WinterRays"
	rays.Spread = 0.6
	rays.Parent = Lighting
	local tone = Instance.new("ColorCorrectionEffect")
	tone.Name = "WinterTone"
	tone.Parent = Lighting
	return { atmosphere = atmosphere, bloom = bloom, rays = rays, tone = tone }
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
	local fx = makeLighting()

	local player = Players.LocalPlayer
	local wasIndoors = false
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
		local from, to, t = SkyMoods.pick(SKY.Moods, SKY.HoldSeconds, SKY.BlendSeconds, now)
		-- A mood earlier in the day than the last one means the clock rolls over midnight.
		local toClock = if to.ClockTime < from.ClockTime then to.ClockTime + 24 else to.ClockTime
		Lighting.ClockTime = lerp(from.ClockTime, toClock, t) % 24
		Lighting.Brightness = lerp(from.Brightness, to.Brightness, t)
		local sunT = math.clamp(
			(Lighting.Brightness - SKY.SunTintBrightness.Min)
				/ (SKY.SunTintBrightness.Max - SKY.SunTintBrightness.Min),
			0,
			1
		)
		Lighting.ColorShift_Top = Color3.new(0, 0, 0):Lerp(SKY.SunTint, sunT) -- no warm cast in moonlight
		Lighting.Ambient = from.Ambient:Lerp(to.Ambient, t)
		Lighting.OutdoorAmbient = from.OutdoorAmbient:Lerp(to.OutdoorAmbient, t)
		fx.atmosphere.Density = lerp(from.Atmosphere.Density, to.Atmosphere.Density, t)
		fx.atmosphere.Haze = lerp(from.Atmosphere.Haze, to.Atmosphere.Haze, t)
		fx.atmosphere.Color = from.Atmosphere.Color:Lerp(to.Atmosphere.Color, t)
		fx.atmosphere.Decay = from.Atmosphere.Decay:Lerp(to.Atmosphere.Decay, t)
		fx.bloom.Intensity = lerp(from.BloomIntensity, to.BloomIntensity, t)
		fx.bloom.Threshold = lerp(from.BloomThreshold, to.BloomThreshold, t)
		fx.tone.TintColor = from.ColorCorrection.TintColor:Lerp(to.ColorCorrection.TintColor, t)
		fx.tone.Saturation = lerp(from.ColorCorrection.Saturation, to.ColorCorrection.Saturation, t)
		fx.tone.Contrast = lerp(from.ColorCorrection.Contrast, to.ColorCorrection.Contrast, t)
		fx.rays.Intensity = lerp(from.SunRaysIntensity, to.SunRaysIntensity, t)
		-- IndoorAmbience sets "Indoors"; no snow falls through a roof.
		local indoors = player:GetAttribute("Indoors") == true
		flurry.Rate = if indoors then 0 else lerp(from.SnowPerSecond, to.SnowPerSecond, t)
		if indoors and not wasIndoors then
			flurry:Clear()
		end
		wasIndoors = indoors
		local glow = lerp(from.AuroraGlow, to.AuroraGlow, t)
		local reducedMotion = PopImpact.ReducedMotion()
		local amp = AURORA_CFG.CurveAmplitude
		for i, beam in beams do
			beam.Enabled = glow > 0
			beam.Brightness = AURORA_CFG.BrightnessScale * glow
			beam.TextureSpeed = if reducedMotion
				then 0
				else AURORA_CFG.TextureSpeedBase + (i - 1) * AURORA_CFG.TextureSpeedStep
			if reducedMotion then
				beam.CurveSize0 = amp * math.sin(i)
				beam.CurveSize1 = -amp * math.cos(i * 1.7)
			else
				beam.CurveSize0 = amp * math.sin(now * 0.07 + i)
				beam.CurveSize1 = -amp * math.cos(now * 0.05 + i * 1.7)
			end
		end
	end)
end

return WinterSky
