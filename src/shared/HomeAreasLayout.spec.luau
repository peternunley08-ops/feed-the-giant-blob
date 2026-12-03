--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["HomeAreasLayout.spec"])()

local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local Config = require(script.Parent.Config)
local HomeAreasLayout = require(script.Parent.HomeAreasLayout)
local LodgeMath = require(script.Parent.LodgeMath)
local VillageHomesLayout = require(script.Parent.VillageHomesLayout)
local VillageStallMath = require(script.Parent.VillageStallMath)

local PLAZA_RADIUS = 52
local PATH_FROM, PATH_TO, PATH_CLEAR = 34, 120, 9 -- path half width 7, Sky Lap arch half width 9
local SQUISH_PARK = Vector3.new(-66.5, 0, -27.5)
local SQUISH_RADIUS = 27 -- 38 x 38 floor, half diagonal

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function segmentDist(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return flatDist(p, a + ab * t)
end

return function()
	local cfg = Config.HomeAreas
	local season = Config.Season
	local discs = {
		{ "village", season.Village.Center, season.Village.Radius + season.Village.SkipMargin },
		{ "lake", season.Scenes.Lake.Center, season.Scenes.Lake.SkipRadius },
		{ "market", season.Scenes.Market.Center, season.Scenes.Market.SkipRadius },
		{
			"sky deck",
			season.Islands.Deck.Center,
			season.Islands.Deck.SkipRadius or season.Islands.Deck.Radius,
		},
		{ "bell tower", season.BellTower.Center, season.BellTower.SkipRadius },
		{ "squish park", SQUISH_PARK, SQUISH_RADIUS },
	}
	for _, pile in season.Snowballs.Piles do
		table.insert(discs, { "snow pile", pile, season.Snowballs.DecorSkipRadius })
	end
	for _, spot in cfg.Reserved do
		table.insert(discs, { "Bubble Lagoon corner", spot.Center, spot.Radius })
	end

	-- Rewards: small, server-side, and only the two kinds HomeAreas knows how to grant.
	assert(cfg.CooldownSeconds >= 60 and cfg.YumSeconds > 0, "rewards stay small")
	assert(
		VillageStallMath.cookieCoins(1, cfg.CoinsPerTier, cfg.MinCoins, cfg.MaxCoins)
			== cfg.MinCoins,
		"tier 1 gets MinCoins"
	)
	assert(
		VillageStallMath.cookieCoins(99, cfg.CoinsPerTier, cfg.MinCoins, cfg.MaxCoins)
			== cfg.MaxCoins,
		"high tiers cap at MaxCoins"
	)

	local seen: { [string]: boolean } = {}
	for _, area in cfg.List do
		local id = area.Id
		assert(not seen[id], id .. ": duplicate Id")
		seen[id] = true
		assert(area.Reward == "Coins" or area.Reward == "Yum", id .. ": unknown reward")
		assert(HomeAreasLayout.byId(id) == area, id .. ": byId")
		local c = HomeAreasLayout.center(area)
		local base = HomeAreasLayout.baseCFrame(area)
		assert(base.LookVector:Dot(-c.Unit) > 0.99, id .. ": faces the plaza")
		assert(
			flatDist(HomeAreasLayout.promptPosition(area), c) < area.Radius,
			id .. ": prompt on floor"
		)
		assert(HomeAreasLayout.covers(c), id .. ": covers its center")
		assert(c.Magnitude >= PLAZA_RADIUS + area.Radius, id .. ": clear of the plaza")

		for lane = 0, 7 do
			local dir = Vector3.new(math.sin(lane * math.pi / 4), 0, math.cos(lane * math.pi / 4))
			local clear = segmentDist(c, dir * PATH_FROM, dir * PATH_TO)
			assert(clear >= area.Radius + PATH_CLEAR, id .. ": clear of path " .. lane)
		end
		for _, disc in discs do
			local name, center, radius = disc[1] :: string, disc[2] :: Vector3, disc[3] :: number
			assert(flatDist(c, center) >= area.Radius + radius, id .. ": overlaps " .. name)
		end
		for _, other in cfg.List do
			if other ~= area then
				local gap = flatDist(c, HomeAreasLayout.center(other)) - area.Radius - other.Radius
				assert(gap >= 4, id .. ": overlaps " .. other.Id)
			end
		end
		local points = HomeAreasLayout.rim(area, 16)
		table.insert(points, c)
		for _, p in points do
			assert(ChristmasVillageLayout.isInsideMap(p), id .. ": off the map")
			assert(not ChristmasVillageLayout.isNearPlotLane(p), id .. ": on a plot lane")
			assert(not VillageHomesLayout.covers(p), id .. ": on a walk-in home")
			assert(not LodgeMath.covers(p, season.Lodge), id .. ": on Hillside Lodge")
			assert(not LodgeMath.covers(p, Config.Worlds.CandyCliffs), id .. ": on Candy Cliffs")
			assert(not LodgeMath.covers(p, Config.Worlds.BubbleLagoon), id .. ": on Bubble Lagoon")
		end
	end
	-- Bearings: east (Angle 0) to north (Angle 90) is 315 degrees, and back is 135.
	local east = { Angle = 0, Ring = 100 } :: HomeAreasLayout.Area
	local north = { Angle = 90, Ring = 100 } :: HomeAreasLayout.Area
	local toNorth = HomeAreasLayout.bearing(east, north)
	local toEast = HomeAreasLayout.bearing(north, east)
	assert(math.abs(toNorth - 315) < 0.01, "bearing: east to north is 315")
	assert(math.abs((toNorth - toEast) % 360 - 180) < 0.01, "bearing: opposite pairs differ by 180")
	for _, from in cfg.List do
		for _, to in cfg.List do
			if from ~= to then
				local b = HomeAreasLayout.bearing(from, to)
				assert(b >= 0 and b < 360, from.Id .. ": bearing in [0, 360)")
			end
		end
	end
	assert(not HomeAreasLayout.covers(Vector3.zero), "plaza stays open")
	print("HomeAreasLayout.spec passed")
end
