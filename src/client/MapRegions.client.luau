--!strict
-- Map regions (issue #365): five big areas, built on each client all year. Each quadrant gets a
-- tinted ground patch and one big landmark; Blob Plaza (the center) keeps the Great Gloop.
-- Cosmetic only: nothing here touches feeding, plots, worlds or the hub prompts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRegionsMath = require(ReplicatedStorage.Shared.MapRegionsMath)
local MapStructuresLayout = require(ReplicatedStorage.Shared.MapStructuresLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)
local Startup = require(script.Parent.Startup)

local cfg = Config.MapRegions
local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
local TRUNK, WHITE, COAL = BlobmasParts.TRUNK, BlobmasParts.WHITE, BlobmasParts.COAL
local SNOW, BULBS = BlobmasParts.SNOW, BlobmasParts.BULBS
local LEAF, LEAF_DARK = BlobmasParts.PINE, BlobmasParts.PINE_DARK
local TINT_TOP = 0.04 -- just above the ground top (y = 0), under the paths (bottom 0.05)
local PETALS = {
	Color3.fromRGB(255, 120, 170),
	Color3.fromRGB(255, 210, 80),
	Color3.fromRGB(170, 140, 255),
}

type Builder = BlobmasParts.Builder

local function solid(p: Part): Part
	p.CanCollide = true -- trunks and towers block players like any wall
	return p
end

local function roundTree(b: Builder, base: CFrame, scale: number)
	solid(b.disc(base, 0, 6 * scale, 1.6 * scale, TRUNK))
	b.part(Ball, Vector3.one * 7 * scale, base * CFrame.new(0, 8 * scale, 0), LEAF)
end

local function flower(b: Builder, base: CFrame, color: Color3, scale: number)
	b.disc(base, 0, 2.2 * scale, 0.3 * scale, LEAF)
	b.part(Ball, Vector3.one * 1.4 * scale, base * CFrame.new(0, 2.4 * scale, 0), color)
end

-- `count` spots on a ring of radius r around the landmark (in landmark space).
local function ring(count: number, r: number, offset: number?): { CFrame }
	local spots = {}
	for i = 1, count do
		local a = (i + (offset or 0)) / count * math.pi * 2
		table.insert(spots, CFrame.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	return spots
end

-- Sunny Hills: a round grassy hill with a striped windmill on top.
local function windmill(b: Builder, base: CFrame, region: MapRegionsMath.Region)
	solid(b.part(Ball, Vector3.new(30, 10, 30), base, region.Ground, Enum.Material.Grass))
	local top = base * CFrame.new(0, 4.5, 0)
	for i = 0, 5 do
		local color = if i % 2 == 0 then WHITE else Color3.fromRGB(255, 150, 120)
		solid(b.disc(top, i * 4, 4, 9 - i * 0.7, color))
	end
	b.part(Ball, Vector3.new(8, 7, 8), top * CFrame.new(0, 24, 0), Color3.fromRGB(235, 90, 90))
	local hub = top * CFrame.new(0, 19, -4.4) -- sails face the plaza (-Z)
	for i = 0, 3 do
		local sail = hub * CFrame.Angles(0, 0, math.rad(45 + i * 90)) * CFrame.new(0, 7, 0)
		b.part(Block, Vector3.new(3.2, 13, 0.4), sail, PETALS[i % #PETALS + 1])
	end
	b.part(Ball, Vector3.one * 2.4, hub, Color3.fromRGB(255, 210, 80))
	for _, spot in ring(8, 15.5) do
		flower(b, base * spot, PETALS[1], 1.2)
	end
end

-- Flower Valley: a giant smiling sunflower in a ring of tulips.
local function sunflower(b: Builder, base: CFrame)
	solid(b.disc(base, 0, 30, 2.4, LEAF))
	for _, side in { -1, 1 } do
		b.part(Ball, Vector3.new(8, 1, 3.5), base * CFrame.new(side * 4, 12 + side * 3, 0), LEAF)
	end
	local head = base * CFrame.new(0, 32, 0) -- the face looks at the plaza (-Z)
	for _, spot in ring(12, 7) do
		local petal = head * CFrame.new(spot.Position.X, spot.Position.Z, 0)
		b.part(Ball, Vector3.new(5, 5, 1.2), petal, Color3.fromRGB(255, 205, 60))
	end
	b.part(Ball, Vector3.new(11, 11, 2.4), head, Color3.fromRGB(150, 95, 50))
	for _, x in { -1.8, 1.8 } do
		b.part(Ball, Vector3.one * 1.3, head * CFrame.new(x, 1.4, -1.2), COAL)
	end
	b.part(Block, Vector3.new(3.4, 0.5, 0.4), head * CFrame.new(0, -1.8, -1.2), COAL)
	for i, spot in ring(14, 11) do
		flower(b, base * spot, PETALS[i % #PETALS + 1], 1.4)
	end
end

-- Bubble Lake: a round pond with lily pads and a candy-striped lighthouse on its island.
local function lighthouse(b: Builder, base: CFrame)
	local water = b.disc(base, -0.3, 0.42, 38, Color3.fromRGB(90, 190, 255), Enum.Material.Glass)
	water.Transparency = 0.15
	b.disc(base, 0, 0.6, 12, Color3.fromRGB(240, 220, 160), Enum.Material.Sand)
	for i = 0, 6 do
		local color = if i % 2 == 0 then WHITE else Color3.fromRGB(240, 90, 100)
		solid(b.disc(base, 0.6 + i * 4, 4, 7 - i * 0.4, color))
	end
	b.disc(base, 28.6, 3, 5.6, Color3.fromRGB(255, 230, 120), Enum.Material.Neon)
	b.part(Ball, Vector3.new(7, 4, 7), base * CFrame.new(0, 32, 0), Color3.fromRGB(240, 90, 100))
	for _, spot in ring(7, 13, 0.3) do
		b.disc(base * spot, 0.12, 0.2, 3.6, Color3.fromRGB(80, 180, 90))
	end
end

-- Whisper Woods: one huge round-canopy wishing tree with glowing fruit, in a little grove.
local function wishingTree(b: Builder, base: CFrame)
	solid(b.disc(base, 0, 24, 7, TRUNK))
	local crown = base * CFrame.new(0, 28, 0)
	b.part(Ball, Vector3.one * 22, crown, LEAF)
	for _, spot in ring(4, 9) do
		b.part(Ball, Vector3.one * 14, crown * spot * CFrame.new(0, -3, 0), LEAF_DARK)
	end
	for i, spot in ring(8, 11.5, 0.5) do
		local fruit = crown * spot * CFrame.new(0, -5, 0)
		b.part(Ball, Vector3.one * 1.6, fruit, PETALS[i % #PETALS + 1], Enum.Material.Neon)
	end
	for _, spot in ring(6, 14, 0.5) do
		roundTree(b, base * spot, 0.9)
	end
end

-- A big floating name sign (icon + name) that reads from anywhere on the map.
local function label(b: Builder, model: Model, region: MapRegionsMath.Region, height: number)
	local anchor = b.part(
		Block,
		Vector3.one,
		CFrame.new(MapRegionsMath.center(region)) + Vector3.yAxis * height,
		WHITE
	)
	anchor.Name = "LabelAnchor"
	anchor.Transparency = 1
	local sign = Instance.new("BillboardGui")
	sign.Name = "AreaLabel"
	sign.Size = UDim2.fromScale(cfg.LabelSize.X, cfg.LabelSize.Y)
	sign.LightInfluence = 0
	sign.MaxDistance = cfg.LabelMaxDistance
	sign.Parent = anchor
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = region.Icon .. " " .. region.Name
	text.TextScaled = true
	text.Font = Enum.Font.FredokaOne
	text.TextColor3 = WHITE
	text.TextStrokeColor3 = region.Ground:Lerp(COAL, 0.5) -- each area's own color, dark enough to read
	text.TextStrokeTransparency = 0
	text.Parent = sign
	model:SetAttribute("Label", text.Text)
end

-- Light winter touches: a snow cap on the landmark, a ring of bulbs and a few snowy patches.
local function winterDressing(b: Builder, model: Model, region: MapRegionsMath.Region)
	local box, size = model:GetBoundingBox() -- only its top is used; the flat patch adds width
	local top = box.Position.Y + size.Y / 2
	local center = MapRegionsMath.center(region)
	b.part(
		Ball,
		Vector3.new(cfg.WinterCapSize, 2, cfg.WinterCapSize),
		CFrame.new(center.X, top, center.Z),
		SNOW,
		Enum.Material.Snow
	)
	local base = MapRegionsMath.baseCFrame(region)
	for i, spot in ring(cfg.WinterBulbs, region.Radius + 2) do
		b.bulb(base * spot * CFrame.new(0, 0.8, 0), BULBS[i % #BULBS + 1], 1.2)
	end
	local patch = CFrame.new(MapRegionsMath.tintCenter(region))
	for _, spot in ring(cfg.WinterPatches, cfg.TintRadius * 0.55, 0.25) do
		local frame = patch * spot
		if
			not MapStructuresLayout.coversDistrict(region, frame.Position, cfg.WinterPatchSize / 2)
		then
			b.disc(frame, TINT_TOP, 0.06, cfg.WinterPatchSize, SNOW, Enum.Material.Snow)
		end
	end
end

local LANDMARKS: { [string]: (Builder, CFrame, MapRegionsMath.Region) -> () } = {
	SunnyHills = windmill,
	FlowerValley = sunflower,
	BubbleLake = lighthouse,
	WhisperWoods = wishingTree,
}

if not Startup.Wait(workspace, "Map", "MapRegions") then
	return
end
local folder = Instance.new("Folder")
folder.Name = "MapRegions"
folder.Parent = workspace
-- shortcut: the date is checked once at join, so the dressing stays until rejoin; fine for a cosmetic.
local winter = MapRegionsMath.isWinter(os.time())
for _, region in cfg.List do
	local model = Instance.new("Model")
	model.Name = region.Id
	model.Parent = folder
	local b = BlobmasParts.makeBuilder(model)
	if region.Ring == 0 then
		label(b, model, region, cfg.PlazaLabelHeight)
	else
		local patch = CFrame.new(MapRegionsMath.tintCenter(region))
		b.disc(patch, TINT_TOP - 0.1, 0.1, cfg.TintRadius * 2, region.Ground, region.Material)
		local build = LANDMARKS[region.Id]
		if build then
			build(b, MapRegionsMath.baseCFrame(region), region)
		else
			warn("MapRegions: no landmark for " .. region.Id)
		end
		if winter then
			winterDressing(b, model, region)
		end
		label(b, model, region, cfg.LabelHeight)
		task.wait() -- spread the part creation over a few frames
	end
end
