--!strict
-- Map structures (issue #394): where the client-only stone and brass detail sits. Pure math shared
-- by MapStructures.client and MapStructuresLayout.spec.

local Config = require(script.Parent.Config)
local MapRegionsMath = require(script.Parent.MapRegionsMath)

local cfg = Config.MapStructures

local MapStructuresLayout = {}

-- Ground frame on spoke `k` (1..Spokes, spoke 1 points at +X like Map.Paths.Path1).
-- -Z (LookVector) points outward along the spoke, +X is to the side.
function MapStructuresLayout.spokeFrame(k: number): CFrame
	local a = math.rad((k - 1) * 360 / cfg.Spokes)
	return CFrame.lookAt(Vector3.zero, Vector3.new(math.cos(a), 0, math.sin(a)))
end

-- Ground point `ring` studs out along spoke `k`, `side` studs off its centerline.
function MapStructuresLayout.spokePoint(k: number, ring: number, side: number): Vector3
	return (MapStructuresLayout.spokeFrame(k) * CFrame.new(side, 0, -ring)).Position
end

-- The two gate posts of spoke `k`.
function MapStructuresLayout.archPosts(k: number): (Vector3, Vector3)
	return MapStructuresLayout.spokePoint(k, cfg.ArchRing, -cfg.ArchHalfWidth),
		MapStructuresLayout.spokePoint(k, cfg.ArchRing, cfg.ArchHalfWidth)
end

-- Plot compound spots, built from a plot's live BlobAnchor and PlotSpawn positions.
-- Frames are on the ground (y 0) and face outward (toward PlotSpawn).
export type PlotSpots = {
	pergolas: { CFrame }, -- the two inward (plaza-side) pad corners
	crates: { CFrame }, -- behind PlotSpawn, beyond the drop apron
	lantern: CFrame, -- behind PlotSpawn
}

function MapStructuresLayout.plotSpots(anchor: Vector3, spawn: Vector3): PlotSpots
	local a, s = Vector3.new(anchor.X, 0, anchor.Z), Vector3.new(spawn.X, 0, spawn.Z)
	local frame = CFrame.lookAt(a, s)
	local c, back = cfg.PergolaCorner, (s - a).Magnitude + cfg.SpawnPropsBehind
	return {
		pergolas = { frame * CFrame.new(-c, 0, c), frame * CFrame.new(c, 0, c) },
		crates = {
			frame * CFrame.new(-cfg.SpawnCrateSide, 0, -back),
			frame * CFrame.new(cfg.SpawnCrateSide, 0, -back),
		},
		lantern = frame * CFrame.new(0, 0, -back),
	}
end

-- Rim cliffs: `base` sits at the middle of the cliff's inner face on RimBaseY, -Z pointing
-- away from the map. Seeded, so every client builds the same rim.
export type Cliff = { base: CFrame, width: number, height: number, depth: number, fall: boolean }

function MapStructuresLayout.rimCliffs(): { Cliff }
	local rng = Random.new(cfg.RimSeed)
	local cliffs: { Cliff } = {}
	local step = cfg.RimSpan * 2 / cfg.RimCliffsPerSide
	for side = 0, 3 do
		local a = math.rad(side * 90)
		local edge = CFrame.lookAt(Vector3.zero, Vector3.new(math.cos(a), 0, math.sin(a)))
		for i = 1, cfg.RimCliffsPerSide do
			local x = -cfg.RimSpan + (i - 0.5) * step + rng:NextNumber(-4, 4)
			table.insert(cliffs, {
				base = edge * CFrame.new(x, cfg.RimBaseY, -cfg.RimInner),
				width = step + rng:NextNumber(9, 14), -- overlap even with opposite 4-stud jitters
				height = rng:NextNumber(cfg.RimHeightMin, cfg.RimHeightMax),
				depth = cfg.RimDepth,
				fall = #cliffs % cfg.RimFallEvery == 0,
			})
		end
	end
	return cliffs
end

-- The full cobblestone footprint, including its outer curb.
function MapStructuresLayout.coversDistrict(
	region: MapRegionsMath.Region,
	p: Vector3,
	radius: number
): boolean
	local d = p - MapRegionsMath.center(region)
	local limit = region.Radius + cfg.DistrictPaveMargin + cfg.DistrictCurbWidth + radius
	return d.X * d.X + d.Z * d.Z <= limit * limit
end

-- District square lantern posts around a MapRegions landmark, on the ground, set between the
-- winter string-light bulbs (which sit every 45 degrees).
function MapStructuresLayout.districtPosts(region: MapRegionsMath.Region): { CFrame }
	local base, posts = MapRegionsMath.baseCFrame(region), {}
	local r = region.Radius + cfg.DistrictPostMargin
	for i = 1, cfg.DistrictPosts do
		local a = (i + 0.25) / cfg.DistrictPosts * math.pi * 2
		table.insert(posts, base * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	return posts
end

return table.freeze(MapStructuresLayout)
