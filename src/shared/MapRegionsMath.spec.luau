--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["MapRegionsMath.spec"])()

local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local Config = require(script.Parent.Config)
local HomeAreasLayout = require(script.Parent.HomeAreasLayout)
local LodgeMath = require(script.Parent.LodgeMath)
local MapRegionsMath = require(script.Parent.MapRegionsMath)
local Schedule = require(script.Parent.Schedule)
local VillageHomesLayout = require(script.Parent.VillageHomesLayout)

local PLAZA_RADIUS = 52
local SQUISH_PARK, SQUISH_RADIUS = Vector3.new(-66.5, 0, -27.5), 27
local MAP_HALF = 280

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

return function()
	local cfg = Config.MapRegions
	local season = Config.Season
	local discs = {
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

	assert(#cfg.List == 5, "five regions")
	local seen: { [string]: boolean } = {}
	for _, region in cfg.List do
		local id = region.Id
		assert(not seen[id], id .. ": duplicate Id")
		seen[id] = true
		if region.Ring > 0 then
			local c = MapRegionsMath.center(region)
			assert(MapRegionsMath.covers(c), id .. ": covers its center")
			assert(
				MapRegionsMath.baseCFrame(region).LookVector:Dot(-c.Unit) > 0.99,
				id .. ": faces plaza"
			)
			assert(c.Magnitude >= PLAZA_RADIUS + region.Radius, id .. ": clear of the plaza")
			for _, disc in discs do
				local name, center, radius =
					disc[1] :: string, disc[2] :: Vector3, disc[3] :: number
				assert(flatDist(c, center) >= region.Radius + radius, id .. ": overlaps " .. name)
			end
			for i = 0, 16 do
				local a = i / 16 * math.pi * 2
				local p = if i == 16
					then c
					else c + Vector3.new(math.cos(a), 0, math.sin(a)) * region.Radius
				assert(ChristmasVillageLayout.isInsideMap(p), id .. ": off the map")
				assert(not ChristmasVillageLayout.isNearPlotLane(p), id .. ": on a plot lane")
				assert(not VillageHomesLayout.covers(p), id .. ": on a walk-in home")
				assert(not LodgeMath.covers(p, season.Lodge), id .. ": on Hillside Lodge")
				assert(
					not LodgeMath.covers(p, Config.Worlds.CandyCliffs),
					id .. ": on Candy Cliffs"
				)
				assert(
					not LodgeMath.covers(p, Config.Worlds.BubbleLagoon),
					id .. ": on Bubble Lagoon"
				)
			end
			-- The landmark sits on its own region's ground patch; patches stay on the map, off the plaza.
			local tint = MapRegionsMath.tintCenter(region)
			assert(
				flatDist(c, tint) <= cfg.TintRadius - region.Radius,
				id .. ": landmark on its patch"
			)
			assert(
				tint.Magnitude - cfg.TintRadius >= PLAZA_RADIUS,
				id .. ": patch clear of the plaza"
			)
			assert(
				math.max(math.abs(tint.X), math.abs(tint.Z)) + cfg.TintRadius <= MAP_HALF,
				id .. ": patch on map"
			)
			for _, other in cfg.List do
				if other ~= region and other.Ring > 0 then
					local gap = flatDist(tint, MapRegionsMath.tintCenter(other))
					assert(gap >= cfg.TintRadius * 2, id .. ": patch overlaps " .. other.Id)
				end
			end
		end
	end
	assert(not MapRegionsMath.covers(Vector3.zero), "plaza stays open")

	-- Winter touches: on through all of Dec 26 (Pacific), off from Dec 27.
	local u = cfg.WinterUntil
	local cutoff = Schedule.PacificToUtc(u.Year, u.Month, u.Day, u.Hour, u.Minute)
	assert(
		MapRegionsMath.isWinter(Schedule.PacificToUtc(2026, 12, 3, 12, 0)),
		"winter in early December"
	)
	assert(MapRegionsMath.isWinter(Schedule.PacificToUtc(2026, 12, 26, 23, 59)), "winter on Dec 26")
	assert(MapRegionsMath.isWinter(cutoff - 1), "winter just before the cutoff")
	assert(not MapRegionsMath.isWinter(cutoff), "green at the cutoff")
	assert(
		not MapRegionsMath.isWinter(Schedule.PacificToUtc(2026, 12, 27, 0, 1)),
		"green on Dec 27"
	)
	assert(
		not MapRegionsMath.isWinter(Schedule.PacificToUtc(2027, 1, 15, 12, 0)),
		"green in January"
	)
	print("MapRegionsMath.spec passed")
end
