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

local function assertClear(p: Vector3, radius: number, what: string, own: string?)
	for _, disc in footprints() do
		local name, center, r = disc[1] :: string, disc[2] :: Vector3, disc[3] :: number
		assert(name == own or flatDist(p, center) >= r + radius, what .. " overlaps " .. name)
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

	-- Plot compounds (Plot1: BlobAnchor (140, 0, 0), PlotSpawn (188, 0, 0)) stay out of the drop
	-- apron, off the pad's spoke and on the map.
	local drops = Config.SurpriseDrops
	local anchor, spawn = Vector3.new(140, 1.2, 0), Vector3.new(188, 0.3, 0)
	local spots = MapStructuresLayout.plotSpots(anchor, spawn)
	local function outOfApron(cf: CFrame, what: string)
		local d = cf.Position - Vector3.new(anchor.X, 0, anchor.Z)
		local off = math.deg(math.acos(math.clamp(d.Unit:Dot(Vector3.xAxis), -1, 1)))
		assert(
			d.Magnitude > drops.ApronOuter + 1 or off > drops.ApronHalfAngle,
			what .. " in drop apron"
		)
	end
	for _, cf in spots.pergolas do
		outOfApron(cf, "pergola post")
		assert(math.abs(cf.Position.Z) > cfg.SpokeHalfWidth + 2, "pergola post on the spoke")
		assert(math.abs(cf.Position.X - anchor.X) > 20, "pergola post on the pad")
	end
	for _, cf in { spots.crates[1], spots.crates[2], spots.lantern } do
		outOfApron(cf, "spawn prop")
		assert(cf.Position.X > spawn.X + 4 + 1, "spawn prop on PlotSpawn")
		assert(cf.Position.X < 276, "spawn prop off the map")
	end

	-- Rim cliff faces meet the ground edge on every side, and the cliffs are seeded.
	local cliffs = MapStructuresLayout.rimCliffs()
	assert(#cliffs == cfg.RimCliffsPerSide * 4, "cliffs on all four edges")
	for i, cliff in cliffs do
		local p = cliff.base.Position
		local outward = p:Dot(cliff.base.LookVector)
		assert(outward >= 279 and outward <= 280, "cliff " .. i .. " meets the ground edge")
		local nextCliff = cliffs[i + 1]
		if nextCliff and i % cfg.RimCliffsPerSide ~= 0 then
			assert(
				(nextCliff.base.Position - p).Magnitude < (cliff.width + nextCliff.width) / 2,
				"cliff faces overlap"
			)
		end
		assert(
			cliff.base.LookVector:Dot(Vector3.new(p.X, 0, p.Z).Unit) > 0.5,
			"cliff " .. i .. " faces out"
		)
	end
	assert(MapStructuresLayout.rimCliffs()[5].height == cliffs[5].height, "rim is seeded")

	-- District squares stay inside the landmark's winter-fill skip and off every spoke, pad and
	-- drop apron (checked at each lantern post and around the cobble square's edge).
	local function offLanes(p: Vector3, what: string)
		for k = 1, cfg.Spokes do
			local q = MapStructuresLayout.spokeFrame(k):PointToObjectSpace(p)
			local along = -q.Z
			local onSpoke = along > 30 and along < 124 and math.abs(q.X) < cfg.SpokeHalfWidth + 2
			assert(not onSpoke, what .. " on spoke " .. k)
			assert(not (math.abs(along - 140) < 21 and math.abs(q.X) < 21), what .. " on pad " .. k)
			local d = Vector3.new(q.X, 0, along - 140) -- +Z is outward here, like the apron
			local off = math.deg(math.acos(math.clamp(d.Unit:Dot(Vector3.zAxis), -1, 1)))
			assert(
				d.Magnitude > drops.ApronOuter + 1 or off > drops.ApronHalfAngle,
				what .. " in apron " .. k
			)
		end
	end
	for _, region in Config.MapRegions.List do
		if region.Ring > 0 then
			local center = MapRegionsMath.center(region)
			local snowRadius = Config.MapRegions.WinterPatchSize / 2
			local edge = region.Radius + cfg.DistrictPaveMargin + cfg.DistrictCurbWidth
			assert(
				MapStructuresLayout.coversDistrict(
					region,
					center + Vector3.xAxis * (edge + snowRadius - 0.1),
					snowRadius
				),
				"overlapping snow patch is excluded"
			)
			assert(
				not MapStructuresLayout.coversDistrict(
					region,
					center + Vector3.xAxis * (edge + snowRadius + 0.1),
					snowRadius
				),
				"separate snow patch stays"
			)
			assert(
				region.Radius + cfg.DistrictPaveMargin
					<= region.Radius + Config.MapRegions.DecorMargin,
				region.Id .. " square past the winter-fill skip"
			)
			assertClear(
				center,
				region.Radius + cfg.DistrictPaveMargin,
				region.Id .. " square",
				region.Id
			)
			for _, post in MapStructuresLayout.districtPosts(region) do
				assertClear(post.Position, POST_RADIUS, region.Id .. " post", region.Id)
				offLanes(post.Position, region.Id .. " post")
			end
			for i = 1, 16 do
				local a = i / 16 * math.pi * 2
				local r = region.Radius + cfg.DistrictPaveMargin
				offLanes(
					center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r),
					region.Id .. " square"
				)
			end
		end
	end
	print("MapStructuresLayout.spec passed")
end
