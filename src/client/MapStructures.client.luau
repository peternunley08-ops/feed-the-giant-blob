--!strict
-- Map structures (issue #394): stone, brass and timber detail around the live map, built on each
-- client all year. Cosmetic only: every part comes from BlobmasParts (no collide, no query, no
-- shadow), so nothing here blocks a path, a plot, the POP button, a spawn or a throw.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRegionsMath = require(ReplicatedStorage.Shared.MapRegionsMath)
local MapStructuresLayout = require(ReplicatedStorage.Shared.MapStructuresLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)
local Startup = require(script.Parent.Startup)

local cfg = Config.MapStructures
local Block = Enum.PartType.Block
local Cobble, Wood, Concrete =
	Enum.Material.Cobblestone, Enum.Material.WoodPlanks, Enum.Material.Concrete

local STONE_LIGHT = Color3.fromRGB(234, 229, 220)
local STONE_MID = Color3.fromRGB(186, 180, 174)
local STONE_DARK = Color3.fromRGB(118, 114, 122)
local MARBLE = Color3.fromRGB(252, 246, 234)
local BRASS = Color3.fromRGB(236, 186, 74)
local TIMBER = Color3.fromRGB(132, 86, 52)
local CORAL = Color3.fromRGB(255, 126, 108)
local LAMP_GLOW = Color3.fromRGB(255, 232, 168)

local PLAZA_FLOOR_TOP = 1.05 -- Map.Plaza.Floor top
local SPOKE_START, SPOKE_LENGTH = 34, 86 -- Map.Paths run from r 34 to r 120

type Builder = BlobmasParts.Builder

-- Blob Plaza: two low stone steps outside the coral ring and a gold rune band in the floor.
local function plaza(b: Builder)
	local base = CFrame.identity
	local outer, inner = cfg.PlazaStepRadii[1], cfg.PlazaStepRadii[2]
	b.disc(base, 0, 0.3, outer * 2, STONE_MID, Cobble)
	b.disc(base, 0, 0.6, inner * 2, STONE_LIGHT, Cobble)
	local r = cfg.RuneRingRadius
	b.disc(base, PLAZA_FLOOR_TOP, 0.1, (r + 0.6) * 2, BRASS, Enum.Material.Neon)
	b.disc(base, PLAZA_FLOOR_TOP, 0.12, (r - 0.6) * 2, MARBLE, Enum.Material.Marble)
end

-- One spoke: dark curbs along both edges and a timber-and-brass gate with two lanterns.
local function spoke(b: Builder, k: number)
	local frame = MapStructuresLayout.spokeFrame(k)
	local mid = -(SPOKE_START + SPOKE_LENGTH / 2)
	for _, side in { -1, 1 } do
		local curb = frame * CFrame.new(side * cfg.CurbOffset, 0.25, mid)
		b.part(Block, Vector3.new(0.8, 0.5, SPOKE_LENGTH), curb, STONE_DARK, Concrete)
	end

	local h, hw = cfg.ArchHeight, cfg.ArchHalfWidth
	local gate = frame * CFrame.new(0, 0, -cfg.ArchRing)
	for _, side in { -1, 1 } do
		b.part(
			Block,
			Vector3.new(1.6, h, 1.6),
			gate * CFrame.new(side * hw, h / 2, 0),
			TIMBER,
			Wood
		)
		b.part(
			Block,
			Vector3.new(2.2, 0.6, 2.2),
			gate * CFrame.new(side * hw, h + 0.3, 0),
			BRASS,
			Enum.Material.Metal
		)
		b.bulb(gate * CFrame.new(side * hw, h + 1.4, 0), LAMP_GLOW, 1.4)
	end
	-- Beam is deeper than the 1.6 posts so their front faces never share a plane (z-fighting).
	local beam =
		b.part(Block, Vector3.new(hw * 2 + 3, 1.4, 2), gate * CFrame.new(0, h - 1, 0), CORAL)
	b.part(
		Block,
		Vector3.new(hw * 2 + 1, 0.5, 1.8),
		gate * CFrame.new(0, h - 2, 0),
		BRASS,
		Enum.Material.Metal
	)

	-- One light per gate, no shadows: phones pay for every PointLight under Future lighting.
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = LAMP_GLOW, 16, 1, false
	light.Parent = beam
end

-- A lantern post: timber post, brass cap and a glowing neon lantern (no PointLight).
local function lanternPost(b: Builder, base: CFrame, height: number)
	b.part(Block, Vector3.new(1.4, height, 1.4), base * CFrame.new(0, height / 2, 0), TIMBER, Wood)
	b.part(
		Block,
		Vector3.new(2, 0.5, 2),
		base * CFrame.new(0, height + 0.25, 0),
		BRASS,
		Enum.Material.Metal
	)
	b.bulb(base * CFrame.new(0, height + 1.3, 0), LAMP_GLOW, 1.6)
end

-- One plot: a brass gear ring and pressure pipes at the POP button, timber posts on the two
-- plaza-side pad corners and crates with a lantern behind PlotSpawn. All of it stays out of
-- the drop apron (MapStructuresLayout.spec).
local function plotCompound(b: Builder, plot: Instance)
	local anchor, pop, spawn =
		plot:FindFirstChild("BlobAnchor"),
		plot:FindFirstChild("PopButton"),
		plot:FindFirstChild("PlotSpawn")
	if
		not (
			anchor
			and pop
			and spawn
			and anchor:IsA("BasePart")
			and pop:IsA("BasePart")
			and spawn:IsA("BasePart")
		)
	then
		warn(
			"MapStructures: "
				.. plot:GetFullName()
				.. " is missing BlobAnchor, PopButton or PlotSpawn"
		)
		return
	end
	local spots = MapStructuresLayout.plotSpots(anchor.Position, spawn.Position)
	local outward = spots.lantern - spots.lantern.Position
	local popBase = CFrame.new(pop.Position.X, pop.Position.Y - pop.Size.Y / 2, pop.Position.Z)
		* outward
	b.disc(popBase, 0, 0.1, 9, STONE_DARK, Concrete)
	b.disc(popBase, 0, 0.16, 7.4, BRASS, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		local pipe = popBase * CFrame.new(side * cfg.PopPipeSide, 0, 0)
		b.disc(pipe, 0, 3.2, 0.7, BRASS, Enum.Material.Metal)
		b.bulb(pipe * CFrame.new(0, 3.5, 0), CORAL, 1)
	end
	for _, post in spots.pergolas do
		lanternPost(b, post, cfg.PergolaHeight)
	end
	for i, crate in spots.crates do
		local size = if i == 1 then 2.6 else 2.2
		b.part(Block, Vector3.one * size, crate * CFrame.new(0, size / 2, 0), CORAL, Wood)
	end
	lanternPost(b, spots.lantern, 5)
end

local CLIFF_TIERS = { -- top as a share of the cliff height, color, material
	{ 0.55, Color3.fromRGB(150, 142, 140), Enum.Material.Slate },
	{ 0.8, Color3.fromRGB(176, 166, 160), Enum.Material.Slate },
	{ 1, Color3.fromRGB(240, 178, 192), Enum.Material.Rock }, -- candy-pink crown
}
local TIER_STEP_BACK = 7 -- each tier sits this much farther from the map than the one below
local GRASS = Color3.fromRGB(122, 200, 98)
local GOO = Color3.fromRGB(168, 112, 255)

-- One rim cliff: three stepped tiers, a grass cap and sometimes a goo waterfall with a pool.
local function cliff(b: Builder, c: MapStructuresLayout.Cliff)
	local top = 0
	for i, tier in CLIFF_TIERS do
		top = c.height * tier[1] - cfg.RimBaseY
		local back = (i - 1) * TIER_STEP_BACK
		local width, depth = c.width * (1 - (i - 1) * 0.12), c.depth - back
		local at = c.base * CFrame.new(0, top / 2, -back - depth / 2)
		b.part(Block, Vector3.new(width, top, depth), at, tier[2], tier[3])
		if i == #CLIFF_TIERS then
			b.part(
				Block,
				Vector3.new(width - 2, 1, depth - 2),
				c.base * CFrame.new(0, top + 0.5, -back - depth / 2),
				GRASS,
				Enum.Material.Grass
			)
		end
	end
	if c.fall then
		local fallTop = c.height * CLIFF_TIERS[1][1]
		local face = c.base * CFrame.new(0, -cfg.RimBaseY, 0)
		b.part(
			Block,
			Vector3.new(6, fallTop, 0.6),
			face * CFrame.new(0, fallTop / 2, 0.4),
			GOO,
			Enum.Material.Neon
		)
		b.part(
			Block,
			Vector3.new(12, 0.3, 6),
			face * CFrame.new(0, 0.15, 3),
			GOO,
			Enum.Material.Neon
		)
	end
end

-- District square: a stone-edged cobble square under a MapRegions landmark and lantern posts
-- around it. Flat and inside the landmark's DecorMargin, so the winter fill leaves it clear.
local function districtSquare(b: Builder, region: MapRegionsMath.Region)
	local base = MapRegionsMath.baseCFrame(region)
	local r = region.Radius + cfg.DistrictPaveMargin
	b.disc(base, 0, 0.06, r * 2 + 1.6, STONE_DARK, Concrete) -- 0.02 over the region tint (0.04), 0.03 under the cobble
	b.disc(base, 0.03, 0.06, r * 2, STONE_LIGHT, Cobble)
	for _, post in MapStructuresLayout.districtPosts(region) do
		lanternPost(b, post, cfg.DistrictPostHeight)
	end
end

local folder = Instance.new("Folder")
folder.Name = "MapStructures"
folder.Parent = workspace
local b = BlobmasParts.makeBuilder(folder)

plaza(b)
for k = 1, cfg.Spokes do
	spoke(b, k)
end

for _, c in MapStructuresLayout.rimCliffs() do
	cliff(b, c)
end

for _, region in Config.MapRegions.List do
	if region.Ring > 0 then
		districtSquare(b, region)
	end
end

local map = Startup.Wait(workspace, "Map", "MapStructures")
if map and Startup.Wait(map, "Plots", "MapStructures") then
	for _, plot in CollectionService:GetTagged("Plot") do
		if plot:IsDescendantOf(map) then
			plotCompound(b, plot)
		end
	end
end
