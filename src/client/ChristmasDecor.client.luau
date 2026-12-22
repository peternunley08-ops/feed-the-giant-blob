--!strict
-- Blobmas (Christmas) theme: snowfall, festive props on every empty patch
-- of grass, string lights on the plots, candy-cane lamps on the paths and a Santa hat
-- for the Great Gloop. Cosmetic only and built on each client, so gameplay is untouched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ChristmasVillageLayout = require(ReplicatedStorage.Shared.ChristmasVillageLayout)
local HomeAreasLayout = require(ReplicatedStorage.Shared.HomeAreasLayout)
local MapRegionsMath = require(ReplicatedStorage.Shared.MapRegionsMath)
local MapStructuresLayout = require(ReplicatedStorage.Shared.MapStructuresLayout)
local Startup = require(script.Parent.Startup)
local BellTower = require(script.Parent.BellTower)
local BlobmasParts = require(script.Parent.BlobmasParts)
local BubbleLagoon = require(script.Parent.BubbleLagoon)
local CandyCliffs = require(script.Parent.CandyCliffs)
local ChristmasVillage = require(script.Parent.ChristmasVillage)
local FloatingMagic = require(script.Parent.FloatingMagic)
local HillsideLodge = require(script.Parent.HillsideLodge)
local IceSkating = require(script.Parent.IceSkating)
local SnowTrails = require(script.Parent.SnowTrails)
local VillageHomes = require(script.Parent.VillageHomes)
local VillageInteriors = require(script.Parent.VillageInteriors)
local ToyBook = require(script.Parent.ToyBook)
local VillageLife = require(script.Parent.VillageLife)
local VillageShopkeepers = require(script.Parent.VillageShopkeepers)
local VillageShops = require(script.Parent.VillageShops)
local WinterSky = require(script.Parent.WinterSky)
local WinterScenes = require(script.Parent.WinterScenes)
local WishDock = require(script.Parent.WishDock)
local WonderFx = require(script.Parent.WonderFx)
local SkyIslands = require(script.Parent.SkyIslands)

local SEASON = Config.Season
if not SEASON.Christmas then
	return
end

local MAP_HALF = 276 -- Ground is 560 wide; stay just inside the edge.
local PLAZA_CLEAR = 52 -- The plaza ring is 80 wide; grid props stay outside it.
local CELL_JITTER = 0.3 -- How far (in cells) a prop drifts, so rows do not look gridded.
local BUILD_BATCH = 30 -- Props per frame, so joining does not hitch.
local FOREST_CELLS = 1 -- Cells along the map edge that grow a wall of big pines (cells are 48 wide).

local WHITE = BlobmasParts.WHITE
local SNOW = BlobmasParts.SNOW
local PINE = BlobmasParts.PINE
local PINE_DARK = BlobmasParts.PINE_DARK
local TRUNK = BlobmasParts.TRUNK
local RED = BlobmasParts.RED
local GOLD = BlobmasParts.GOLD
local GINGER = BlobmasParts.GINGER
local ORANGE = BlobmasParts.ORANGE
local COAL = BlobmasParts.COAL
local BULBS = BlobmasParts.BULBS

local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT = BlobmasParts.UPRIGHT

local map = Startup.Wait(workspace, "Map", "ChristmasDecor")
if not map then
	return
end

local folder = Instance.new("Folder")
folder.Name = "BlobmasDecor"
folder.Parent = workspace

local decorParts = BlobmasParts.makeBuilder(folder)
local part, disc, bulb = decorParts.part, decorParts.disc, decorParts.bulb
local pick = BlobmasParts.pick

-- Props: `base` sits on the ground, facing -Z.

local function pineTree(base: CFrame, rng: Random, scale: number)
	disc(base, 0, 2.5 * scale, 1.6 * scale, TRUNK)
	local y = 2 * scale
	for i, width in { 10, 7.5, 5 } do
		local w, h = width * scale, 3.4 * scale
		disc(base, y, h, w, if i == 2 then PINE_DARK else PINE)
		disc(base, y + h - 0.2 * scale, 0.4 * scale, w * 0.85, SNOW, Enum.Material.Snow) -- snow ledge, wider than the tier above
		local angle = rng:NextNumber(0, 2 * math.pi)
		bulb(
			base * CFrame.new(math.cos(angle) * w / 2, y + h / 2, math.sin(angle) * w / 2),
			pick(rng, BULBS),
			0.9 * scale
		)
		y += h * 0.8
	end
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

local gatePosts: { Vector3 } = {}
for i = 1, Config.MapStructures.Spokes do
	local left, right = MapStructuresLayout.archPosts(i)
	table.insert(gatePosts, left)
	table.insert(gatePosts, right)
end

local function nearGate(p: Vector3): boolean
	for _, post in gatePosts do
		if (p - post).Magnitude < Config.MapStructures.ArchDecorClear then
			return true
		end
	end
	return false
end

local function nearPlot(p: Vector3): boolean
	for _, seg in plotSegments do
		local ab, ap = flat(seg.b - seg.a), flat(p - seg.a)
		local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		if (ap - ab * t).Magnitude < Config.MapStructures.PlotDecorClear then
			return true
		end
	end
	return false
end

local function nearSnackPile(p: Vector3): boolean
	for _, area in Config.SnackPiles.Areas do
		for _, spot in area.Spots do
			if (p - spot).Magnitude < Config.SnackPiles.DecorClear then
				return true
			end
		end
	end
	return false
end

-- Snow piles are built by the server (Snowballs.luau), so the map check cannot see them.
local function nearSnowPile(p: Vector3): boolean
	for _, pile in SEASON.Snowballs.Piles do
		if flat(p - pile).Magnitude < SEASON.Snowballs.DecorSkipRadius then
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

-- 1. The ground stays green all year (issue #365); falling snow comes from WinterSky.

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
		local count = math.max(math.floor(length / SEASON.PlotLightSpacing), 1)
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

-- 5. Candy-cane lamps on both sides of every path. FloatingMagic circles wisps around their tops.
local lampTops: { Vector3 } = {}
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
				local top = base * CFrame.new(0, 5.5, 0)
				bulb(top, GOLD, 1.3)
				table.insert(lampTops, top.Position)
			end
		end
	end
end

-- 5b. Winter sky: day-night cycle, aurora, mountains, map-edge snowbank and flurries.
WinterSky.start(folder)

-- 6. The Blobmas Village set piece between Plot 1 and Plot 2.
local _, villageLifeParts = ChristmasVillage.build(folder)
VillageLife.start(villageLifeParts)

-- 6b. Frozen skating lake and the cobblestone market lane.
WinterScenes.build(folder)

-- 6b2. The wish lantern basket on a lake dock.
WishDock.build(folder)

-- 6b3. Lake skate rental shack and client-side ice skating.
IceSkating.start(folder)

-- 6c. Walk-in shops and homes in the free gaps between plot lanes.
VillageHomes.build(folder, ground)
VillageInteriors.start(folder) -- 6c2. Swinging doors and flickering hearths for those buildings.
-- 6c3. Cozy shop props and little interactions (cat, register, candy wheel).
VillageShops.start(folder)
ToyBook.start(folder) -- 6c4. Toy workshop and bookshop props (train, jack-in-the-box, lore books).
BellTower.build(folder, ground) -- 6c5. Bell tower whose clock follows the sky and rings each hour.
-- 6c6. A friendly shopkeeper behind each shop counter (sway, wave, speech bubble).
VillageShopkeepers.start(folder)

-- 6d. Village magic: sky lanterns, wisps, giant snowflakes and floating candles.
FloatingMagic.start(folder, lampTops)
-- 6e. Village magic: snow-globe orbs, musical market-tree ornaments, night sleigh parade.
WonderFx.start(folder)
-- Sky Islands, Hillside Lodge, Candy Cliffs and Bubble Lagoon build all year in WorldGatesInit.client.luau.

-- 6f. Snow footprints and frosty breath puffs.
SnowTrails.start(folder, ground)

-- 7. Fill every free cell of grass. Each cell has its own seed, so every player sees
-- the same layout. Only until Config.MapRegions.WinterUntil; after that the map is plain green.
-- shortcut: checked once at join, so props stay until rejoin; re-check live if players notice.
local cell = SEASON.DecorCellSize
local village = SEASON.Village
local villageSkip =
	ChristmasVillageLayout.gridExclusionRadius(village.Radius, village.SkipMargin or 8)
local cells = if MapRegionsMath.isWinter(os.time()) then math.floor(MAP_HALF * 2 / cell) else 0
local gridStart = -cells * cell / 2 -- centred, so every side gets a full pine wall
local jitter = cell * CELL_JITTER
local built = 0
for ix = 0, cells - 1 do
	for iz = 0, cells - 1 do
		local rng = Random.new(SEASON.DecorSeed * 1000 + ix * 100 + iz)
		local p = Vector3.new(
			gridStart + (ix + 0.5) * cell + rng:NextNumber(-jitter, jitter),
			0,
			gridStart + (iz + 0.5) * cell + rng:NextNumber(-jitter, jitter)
		)
		if
			flat(p).Magnitude >= PLAZA_CLEAR
			and not nearPlot(p)
			and not nearGate(p)
			and not ChristmasVillageLayout.cellInVillage(p, village.Center, villageSkip)
			and not WinterScenes.covers(p)
			and not VillageHomes.covers(p)
			and not BellTower.covers(p)
			and not nearSnowPile(p)
			and not nearSnackPile(p)
			and not SkyIslands.covers(p)
			and not HillsideLodge.covers(p)
			and not CandyCliffs.covers(p)
			and not BubbleLagoon.covers(p)
			and not HomeAreasLayout.covers(p)
			and not MapRegionsMath.covers(p)
			and isFree(p)
		then
			local base = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			local roll = rng:NextNumber()
			if math.min(ix, iz, cells - 1 - ix, cells - 1 - iz) < FOREST_CELLS then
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
			else
				-- No gumdrop lamps: a big glowing ball on a thin stick read as clutter floating in the air.
				snowMound(base, rng)
			end
			built += 1
			if built % BUILD_BATCH == 0 then
				task.wait()
			end
		end
	end
end
