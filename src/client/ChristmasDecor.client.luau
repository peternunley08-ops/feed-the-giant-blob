--!strict
-- Blobmas (Christmas) theme: snowfall, a snowy map, festive props on every empty patch
-- of grass, string lights on the plots, candy-cane lamps on the paths and a Santa hat
-- for the Great Gloop. Cosmetic only and built on each client, so gameplay is untouched.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ClientSettings = require(script.Parent.ClientSettings)
local Startup = require(script.Parent.Startup)

local player = Players.LocalPlayer

local SEASON = Config.Season
if not SEASON.Christmas then
	return
end

local MAP_HALF = 276 -- Ground is 560 wide; stay just inside the edge.
local PLAZA_CLEAR = 52 -- The plaza ring is 80 wide; grid props stay outside it.
local PLOT_CLEAR = 30 -- Keeps props off each pad, the walk to its spawn and the growing blob.
local CELL_JITTER = 0.3 -- How far (in cells) a prop drifts, so rows do not look gridded.
local BUILD_BATCH = 30 -- Props per frame, so joining does not hitch.
local FOREST_CELLS = 2 -- Cells along the map edge that grow a wall of big pines.

local WHITE = Color3.fromRGB(250, 252, 255)
local SNOW = Color3.fromRGB(236, 244, 255)
local PINE = Color3.fromRGB(40, 140, 85)
local PINE_DARK = Color3.fromRGB(28, 110, 70)
local TRUNK = Color3.fromRGB(125, 80, 50)
local RED = Color3.fromRGB(235, 60, 75)
local GOLD = Color3.fromRGB(255, 205, 70)
local GINGER = Color3.fromRGB(190, 115, 60)
local ORANGE = Color3.fromRGB(255, 140, 50)
local COAL = Color3.fromRGB(35, 30, 40)
local BULBS = {
	RED,
	GOLD,
	Color3.fromRGB(80, 210, 120),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(255, 130, 200),
}

local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- Cylinders lie along X; this stands them up.

local map = Startup.Wait(workspace, "Map", "ChristmasDecor")
if not map then
	return
end

local folder = Instance.new("Folder")
folder.Name = "BlobmasDecor"
folder.Parent = workspace

local function part(
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	if shape == Ball and (size.X ~= size.Y or size.Y ~= size.Z) then
		-- Ball parts force equal sides, so squashed balls are a block with a sphere mesh.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	else
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false -- Clicks, throws and drop grabs pass straight through decor.
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function bulb(cframe: CFrame, color: Color3, size: number): Part
	return part(Ball, Vector3.one * size, cframe, color, Enum.Material.Neon)
end

-- An upright cylinder whose bottom sits `y` studs above `base`.
local function disc(
	base: CFrame,
	y: number,
	height: number,
	width: number,
	color: Color3,
	material: Enum.Material?
): Part
	return part(
		Cylinder,
		Vector3.new(height, width, width),
		base * CFrame.new(0, y + height / 2, 0) * UPRIGHT,
		color,
		material
	)
end

local function pick(rng: Random, list: { Color3 }): Color3
	return list[rng:NextInteger(1, #list)]
end

-- Props: `base` sits on the ground, facing -Z.

local function pineTree(base: CFrame, rng: Random, scale: number)
	disc(base, 0, 2.5 * scale, 1.6 * scale, TRUNK)
	local y = 2 * scale
	for i, width in { 10, 7.5, 5 } do
		local w, h = width * scale, 3.4 * scale
		disc(base, y, h, w, if i == 2 then PINE_DARK else PINE)
		local angle = rng:NextNumber(0, 2 * math.pi)
		bulb(
			base * CFrame.new(math.cos(angle) * w / 2, y + h / 2, math.sin(angle) * w / 2),
			pick(rng, BULBS),
			0.9 * scale
		)
		y += h * 0.8
	end
	disc(base, y - 0.6 * scale, 0.6 * scale, 4 * scale, SNOW, Enum.Material.Snow)
	bulb(base * CFrame.new(0, y + 0.6 * scale, 0), GOLD, 1.6 * scale)
end

-- The game's mascot, built from snow, in a scarf and Santa hat.
local function snowBlob(base: CFrame, rng: Random)
	part(Ball, Vector3.new(7, 6, 7), base * CFrame.new(0, 3, 0), SNOW, Enum.Material.Snow)
	part(Ball, Vector3.new(0.9, 1.1, 0.6), base * CFrame.new(-1.2, 4, -3), COAL)
	part(Ball, Vector3.new(0.9, 1.1, 0.6), base * CFrame.new(1.2, 4, -3), COAL)
	part(
		Cylinder,
		Vector3.new(1.8, 0.5, 0.5),
		base * CFrame.new(0, 3.2, -3.6) * CFrame.Angles(0, math.rad(90), 0),
		ORANGE
	)
	disc(base, 4.3, 0.8, 6.3, pick(rng, BULBS))
	disc(base, 5.6, 0.6, 4, WHITE, Enum.Material.Snow)
	disc(base, 6.1, 1.6, 3, RED)
	part(Ball, Vector3.one * 1.2, base * CFrame.new(0.4, 8, 0), WHITE)
end

local function presents(base: CFrame, rng: Random)
	for _ = 1, rng:NextInteger(2, 3) do
		local s = rng:NextNumber(2.2, 3.6)
		local cf = base
			* CFrame.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		local ribbon = if rng:NextNumber() < 0.5 then GOLD else WHITE
		part(Block, Vector3.new(s, s * 0.9, s), cf * CFrame.new(0, s * 0.45, 0), pick(rng, BULBS))
		part(
			Block,
			Vector3.new(s + 0.1, s * 0.9 + 0.1, s * 0.25),
			cf * CFrame.new(0, s * 0.45, 0),
			ribbon
		)
		part(Ball, Vector3.new(s * 0.5, s * 0.3, s * 0.5), cf * CFrame.new(0, s * 0.9, 0), ribbon)
	end
end

local function candyCane(base: CFrame, scale: number)
	disc(base, 0, 7 * scale, 0.9 * scale, WHITE)
	for _, y in { 1.2, 3.2, 5.2 } do
		disc(base, y * scale, 0.7 * scale, 1 * scale, RED)
	end
	part(
		Cylinder,
		Vector3.new(2.4, 0.9, 0.9) * scale,
		base * CFrame.new(1 * scale, 7.2 * scale, 0),
		RED
	)
	part(
		Cylinder,
		Vector3.new(1.6, 0.9, 0.9) * scale,
		base * CFrame.new(2.1 * scale, 6.5 * scale, 0) * UPRIGHT,
		WHITE
	)
end

local function gingerbreadHut(base: CFrame, rng: Random)
	local roof = Vector3.new(6.6, 0.6, 3.8)
	part(Block, Vector3.new(6, 4, 5), base * CFrame.new(0, 2, 0), GINGER)
	part(Block, Vector3.new(6.3, 0.4, 5.3), base * CFrame.new(0, 4, 0), WHITE)
	part(
		Block,
		roof,
		base * CFrame.new(0, 5.1, -1.3) * CFrame.Angles(math.rad(-40), 0, 0),
		SNOW,
		Enum.Material.Snow
	)
	part(
		Block,
		roof,
		base * CFrame.new(0, 5.1, 1.3) * CFrame.Angles(math.rad(40), 0, 0),
		SNOW,
		Enum.Material.Snow
	)
	part(
		Block,
		Vector3.new(1.6, 2.6, 0.3),
		base * CFrame.new(0, 1.3, -2.55),
		Color3.fromRGB(90, 50, 30)
	)
	bulb(base * CFrame.new(-2.2, 6.4, 0), pick(rng, BULBS), 1)
	bulb(base * CFrame.new(2.2, 6.4, 0), pick(rng, BULBS), 1)
end

local function snowMound(base: CFrame, rng: Random)
	part(Ball, Vector3.new(8, 2.4, 6), base * CFrame.new(0, 0.2, 0), SNOW, Enum.Material.Snow)
	part(Ball, Vector3.new(4, 2, 4), base * CFrame.new(2.5, 0.4, 1.5), SNOW, Enum.Material.Snow)
	if rng:NextNumber() < 0.5 then
		local sled = base * CFrame.new(-1, 1.5, -1) * CFrame.Angles(0, 0, math.rad(12))
		part(Block, Vector3.new(4, 0.4, 2), sled, RED)
		part(Block, Vector3.new(4.4, 0.3, 0.3), sled * CFrame.new(0, -0.4, 0.8), GOLD)
		part(Block, Vector3.new(4.4, 0.3, 0.3), sled * CFrame.new(0, -0.4, -0.8), GOLD)
	end
end

local function gumdropLamp(base: CFrame, rng: Random)
	disc(base, 0, 6, 0.5, WHITE)
	bulb(base * CFrame.new(0, 6.8, 0), pick(rng, BULBS), 2.4)
end

-- Free-space check: off the plaza and plots, and no map part in the prop's box.
local plotSegments: { { a: Vector3, b: Vector3 } } = {}
local plots = map:FindFirstChild("Plots")
for _, plot in if plots then plots:GetChildren() else {} do
	local pad, spawn = plot:FindFirstChild("Pad"), plot:FindFirstChild("PlotSpawn")
	if pad and spawn and pad:IsA("BasePart") and spawn:IsA("BasePart") then
		table.insert(plotSegments, { a = pad.Position, b = spawn.Position })
	end
end

local ground = map:FindFirstChild("Ground")
-- Only map parts count, so other players' characters never change the layout.
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { map }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function nearPlot(p: Vector3): boolean
	for _, seg in plotSegments do
		local ab, ap = flat(seg.b - seg.a), flat(p - seg.a)
		local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		if (ap - ab * t).Magnitude < PLOT_CLEAR then
			return true
		end
	end
	return false
end

local function isFree(p: Vector3): boolean
	-- The box reaches 0.1 studs above the ground top, so it catches the flat paths too.
	for _, hit in
		workspace:GetPartBoundsInBox(CFrame.new(p.X, 6.6, p.Z), Vector3.new(14, 13, 14), overlap)
	do
		if hit ~= ground then
			return false
		end
	end
	return true
end

-- 1. Snowy ground and falling snow that follows the camera.
if ground and ground:IsA("BasePart") then
	ground.Color = SNOW
	ground.Material = Enum.Material.Snow
end

local snowCloud = part(Block, Vector3.new(160, 1, 160), CFrame.new(0, 60, 0), WHITE)
snowCloud.Transparency = 1
local snow = Instance.new("ParticleEmitter")
snow.Color = ColorSequence.new(WHITE)
snow.LightEmission = 0.3
snow.Size = NumberSequence.new(0.35)
snow.Lifetime = NumberRange.new(7, 9)
snow.Speed = NumberRange.new(5, 8)
snow.Rate = SEASON.SnowPerSecond
snow.EmissionDirection = Enum.NormalId.Bottom
snow.SpreadAngle = Vector2.new(15, 15)
snow.Acceleration = Vector3.new(1.5, 0, 0.8)
snow.RotSpeed = NumberRange.new(-40, 40)
snow.Parent = snowCloud
local function refreshSnow()
	snow.Enabled = not ClientSettings.LowGraphics()
end
player:GetAttributeChangedSignal("LowGraphics"):Connect(refreshSnow)
refreshSnow()
local snowFollowInterval = 1 / Config.Performance.SnowCameraFollowHz
local snowFollowAccum = 0
RunService.Heartbeat:Connect(function(dt)
	snowFollowAccum += dt
	if snowFollowAccum < snowFollowInterval then
		return
	end
	snowFollowAccum %= snowFollowInterval -- keep the remainder so low FPS still hits the Hz
	local camera = workspace.CurrentCamera
	if camera then
		snowCloud.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 40, 0))
	end
end)

-- 2. The plaza: a ring of lights, little trees between the paths, and a banner.
for i = 0, 47 do
	local angle = i / 48 * 2 * math.pi
	bulb(CFrame.new(math.cos(angle) * 40.6, 1.2, math.sin(angle) * 40.6), BULBS[i % #BULBS + 1], 1)
end
for i = 0, 7 do
	local angle = math.rad(22.5 + i * 45)
	-- r=50 sits just outside the plaza ring and 19 studs from each path's centre line.
	pineTree(
		CFrame.new(math.cos(angle) * 50, 0, math.sin(angle) * 50),
		Random.new(SEASON.DecorSeed + i),
		1.2
	)
end
local bannerAnchor = part(Block, Vector3.one, CFrame.new(0, 18, 46), WHITE)
bannerAnchor.Transparency = 1
local banner = Instance.new("BillboardGui")
banner.Size = UDim2.fromScale(34, 6)
banner.LightInfluence = 0
banner.MaxDistance = 160
banner.Parent = bannerAnchor
local bannerText = Instance.new("TextLabel")
bannerText.Size = UDim2.fromScale(1, 1)
bannerText.BackgroundTransparency = 1
bannerText.Text = "Merry Blobmas!"
bannerText.TextScaled = true
bannerText.Font = Enum.Font.FredokaOne
bannerText.TextColor3 = RED
bannerText.TextStrokeColor3 = WHITE
bannerText.TextStrokeTransparency = 0
bannerText.Parent = banner

-- 3. A floppy Santa hat for the Great Gloop. GloopFx breathes, swells and hides the Gloop
-- through its mesh scale and LocalTransparencyModifier, so the hat follows both each frame.
-- It stays low (top about 10 studs above the head) so the wake sign at y=72 stays readable.
local gloop = map:FindFirstChild("Gloop")
local body = gloop and gloop:FindFirstChild("Body")
local bodyMesh = body and body:FindFirstChildOfClass("SpecialMesh")
if body and body:IsA("BasePart") and bodyMesh then
	local root = CFrame.Angles(0, 0, math.rad(-10))
	local hatParts: { { p: Part, offset: CFrame } } = {}
	local function add(p: Part)
		table.insert(hatParts, { p = p, offset = p.CFrame })
	end
	add(disc(root, 0, 3, 30, WHITE, Enum.Material.Snow))
	add(disc(root, 2.5, 4, 24, RED))
	add(disc(root * CFrame.new(2, 0, 0), 6, 3.5, 16, RED))
	add(part(Ball, Vector3.new(9, 6, 9), root * CFrame.new(8, 9, 0), RED))
	add(part(Ball, Vector3.one * 5, root * CFrame.new(14, 6.5, 0), WHITE, Enum.Material.Snow))
	RunService.RenderStepped:Connect(function()
		local scale = bodyMesh.Scale
		local hidden = body.LocalTransparencyModifier >= 1 or scale.Y < 0.8
		local top = body.CFrame * CFrame.new(0, body.Size.Y / 2 * scale.Y - 6, 0)
		for _, h in hatParts do
			h.p.Transparency = if hidden then 1 else 0
			h.p.CFrame = top * h.offset
		end
	end)
end

-- 4. String lights along every plot border.
local plotDecor = map:FindFirstChild("PlotDecor")
for _, border in if plotDecor then plotDecor:GetDescendants() else {} do
	if border:IsA("BasePart") and border.Name:sub(1, 6) == "Border" then
		local alongX = border.Size.X >= border.Size.Z
		local length = if alongX then border.Size.X else border.Size.Z
		local count = math.floor(length / 3.5)
		for i = 0, count do
			local t = -length / 2 + i * length / count
			local offset = if alongX then Vector3.new(t, 0, 0) else Vector3.new(0, 0, t)
			bulb(
				border.CFrame * CFrame.new(offset + Vector3.new(0, border.Size.Y / 2 + 0.4, 0)),
				BULBS[i % #BULBS + 1],
				0.8
			)
		end
	end
end

-- 5. Candy-cane lamps on both sides of every path.
local paths = map:FindFirstChild("Paths")
for _, path in if paths then paths:GetChildren() else {} do
	if path:IsA("BasePart") then
		local half = path.Size.Z / 2 - 6
		for t = -half, half, 18 do
			for _, side in { -1, 1 } do
				local spot = path.CFrame * CFrame.new(side * (path.Size.X / 2 + 1.5), 0, t)
				local base = CFrame.new(spot.Position.X, 0, spot.Position.Z)
				disc(base, 0, 5, 0.6, WHITE)
				disc(base, 2.5, 0.8, 0.7, RED)
				bulb(base * CFrame.new(0, 5.5, 0), GOLD, 1.3)
			end
		end
	end
end

-- 6. Fill every free cell of grass. Each cell has its own seed, so every player sees
-- the same layout.
local cell = SEASON.DecorCellSize
local cells = math.floor(MAP_HALF * 2 / cell)
local forestEdge = MAP_HALF - cell * FOREST_CELLS
local jitter = cell * CELL_JITTER
local built = 0
for ix = 0, cells - 1 do
	for iz = 0, cells - 1 do
		local rng = Random.new(SEASON.DecorSeed * 1000 + ix * 100 + iz)
		local p = Vector3.new(
			-MAP_HALF + (ix + 0.5) * cell + rng:NextNumber(-jitter, jitter),
			0,
			-MAP_HALF + (iz + 0.5) * cell + rng:NextNumber(-jitter, jitter)
		)
		if flat(p).Magnitude >= PLAZA_CLEAR and not nearPlot(p) and isFree(p) then
			local base = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			local roll = rng:NextNumber()
			if math.max(math.abs(p.X), math.abs(p.Z)) > forestEdge then
				pineTree(base, rng, rng:NextNumber(1.6, 2.2))
			elseif roll < 0.36 then
				pineTree(base, rng, rng:NextNumber(0.85, 1.5))
			elseif roll < 0.48 then
				snowBlob(base, rng)
			elseif roll < 0.62 then
				presents(base, rng)
			elseif roll < 0.72 then
				candyCane(base, rng:NextNumber(1, 1.5))
			elseif roll < 0.79 then
				gingerbreadHut(base, rng)
			elseif roll < 0.9 then
				snowMound(base, rng)
			else
				gumdropLamp(base, rng)
			end
			built += 1
			if built % BUILD_BATCH == 0 then
				task.wait()
			end
		end
	end
end
