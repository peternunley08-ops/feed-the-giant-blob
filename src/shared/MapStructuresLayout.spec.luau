--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["MapStructuresLayout.spec"])()

local Config = require(script.Parent.Config)
local HomeAreasLayout = require(script.Parent.HomeAreasLayout)
local MapRegionsMath = require(script.Parent.MapRegionsMath)
local MapStructuresLayout = require(script.Parent.MapStructuresLayout)

local SQUISH_PARK, SQUISH_RADIUS = Vector3.new(-66.5, 0, -27.5), 27
local POST_RADIUS = 1

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Everything a new map structure must stay off: the same footprints MapRegionsMath.spec checks.
local function footprints(): { { any } }
	local season = Config.Season
	local discs: { { any } } = {
		{ "village", season.Village.Center, season.Village.Radius + season.Village.SkipMargin },
		{ "lake", season.Scenes.Lake.Center, season.Scenes.Lake.SkipRadius },
		{ "market", season.Scenes.Market.Center, season.Scenes.Market.SkipRadius },
		{ "sky deck", season.Islands.Deck.Center, season.Islands.Deck.Radius + 6 },
		{ "bell tower", season.BellTower.Center, season.BellTower.SkipRadius },
		{ "squish park", SQUISH_PARK, SQUISH_RADIUS },
	}
	for _, pile in season.Snowballs.Piles do
		table.insert(discs, { "snow pile", pile, season.Snowballs.DecorSkipRadius })
	end
	for _, area in Config.HomeAreas.List do
		table.insert(discs, { area.Id, HomeAreasLayout.center(area), area.Radius + 4 })
	end
	for _, region in Config.MapRegions.List do
		if region.Ring > 0 then
			table.insert(discs, { region.Id, MapRegionsMath.center(region), region.Radius })
		end
	end
	return discs
end

local function assertClear(p: Vector3, radius: number, what: string)
	for _, disc in footprints() do
		local name, center, r = disc[1] :: string, disc[2] :: Vector3, disc[3] :: number
		assert(flatDist(p, center) >= r + radius, what .. " overlaps " .. name)
	end
end

return function()
	local cfg = Config.MapStructures
	-- Spokes line up with Map.Paths (Path1 centre (77, 0), Path2 centre (54.447, 54.447)).
	assert(
		flatDist(MapStructuresLayout.spokePoint(1, 77, 0), Vector3.new(77, 0, 0)) < 0.01,
		"spoke 1"
	)
	assert(
		flatDist(MapStructuresLayout.spokePoint(2, 77, 0), Vector3.new(54.447, 0, 54.447)) < 0.01,
		"spoke 2"
	)
	assert(
		cfg.ArchHalfWidth - POST_RADIUS > cfg.SpokeHalfWidth + 2,
		"gate posts clear of the path and lamps"
	)
	for k = 1, cfg.Spokes do
		local a, b = MapStructuresLayout.archPosts(k)
		assertClear(a, POST_RADIUS, "spoke " .. k .. " gate post")
		assertClear(b, POST_RADIUS, "spoke " .. k .. " gate post")
	end
	print("MapStructuresLayout.spec passed")
end
