--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["LodgeMath.spec"])()

local Config = require(script.Parent.Config)
local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local LodgeMath = require(script.Parent.LodgeMath)
local VillageHomesLayout = require(script.Parent.VillageHomesLayout)

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

return function()
	local cfg = Config.Season.Lodge
	local M = LodgeMath

	-- Sticker index validation.
	local stickerCount = #cfg.Stickers
	assert(stickerCount >= 4, "at least four preset stickers")
	assert(
		M.validSticker(1, stickerCount) and M.validSticker(stickerCount, stickerCount),
		"bounds valid"
	)
	assert(
		not M.validSticker(0, stickerCount) and not M.validSticker(stickerCount + 1, stickerCount),
		"out of range rejected"
	)
	assert(not M.validSticker(1.5, stickerCount), "fractions rejected")
	assert(
		not M.validSticker(0 / 0, stickerCount) and not M.validSticker(math.huge, stickerCount),
		"NaN/inf rejected"
	)
	assert(
		not M.validSticker("1", stickerCount) and not M.validSticker(nil, stickerCount),
		"wrong types rejected"
	)

	-- Server remote payload: exactly one valid index; extra, missing or text args are dropped.
	assert(M.validStampArgs(stickerCount, 2), "one valid index accepted")
	assert(not M.validStampArgs(stickerCount), "no argument rejected")
	assert(not M.validStampArgs(stickerCount, 1, 2), "extra argument rejected")
	assert(not M.validStampArgs(stickerCount, "Merry Blobmas"), "typed text rejected")
	assert(not M.validStampArgs(stickerCount, { 1 }), "table rejected")

	-- Cooldown, reach, and capped guestbook list.
	assert(M.canStamp(nil, 2, 15), "first stamp allowed")
	assert(not M.canStamp(10, 24.9, 15), "inside cooldown rejected")
	assert(M.canStamp(10, 25, 15), "after cooldown allowed")
	assert(M.withinReach(Vector3.zero, Vector3.new(16, 0, 0), 16), "at reach allowed")
	assert(not M.withinReach(Vector3.zero, Vector3.new(16.1, 0, 0), 16), "past reach rejected")

	local list = M.appendStamp({}, { name = "A", sticker = 1 }, 2)
	list = M.appendStamp(list, { name = "B", sticker = 2 }, 2)
	assert(#list == 2 and list[1].name == "A", "under cap keeps both")
	list = M.appendStamp(list, { name = "C", sticker = 3 }, 2)
	assert(#list == 2 and list[1].name == "B" and list[2].name == "C", "full list drops oldest")

	-- Stairs: gentle walkable rise, strictly ascending, never buried by hill tiers.
	local steps = M.stairSteps(cfg)
	assert(#steps == cfg.StepCount and steps[1].rise <= 1, "steps are gentle (<= 1 stud rise)")
	for i = 2, #steps do
		assert(
			steps[i].topY > steps[i - 1].topY and steps[i].z > steps[i - 1].z,
			"steps strictly ascend"
		)
	end
	assert(math.abs(steps[#steps].topY - cfg.HillHeight) < 1e-4, "top step meets summit")
	for t = 1, #cfg.HillRadii do
		local tierTop = (t / #cfg.HillRadii) * cfg.HillHeight
		local tierR = cfg.HillRadii[t]
		local stairAtEdge = cfg.HillHeight
			* (-cfg.StairStartZ - tierR)
			/ (cfg.StairEndZ - cfg.StairStartZ)
		assert(stairAtEdge >= tierTop - 1e-4, "hill tier " .. t .. " stays below stairs")
	end

	-- Piano pitch math: octave doubles PlaybackSpeed.
	local c0 = M.noteSpeed(0, cfg.PianoBaseSpeed)
	local c1 = M.noteSpeed(12, cfg.PianoBaseSpeed)
	assert(math.abs(c1 - c0 * 2) < 1e-6, "octave doubles PlaybackSpeed")

	-- Seats: hearth seats face +Z (hearth); piano seat faces -X (piano).
	local seats = M.seatSpots()
	assert(#seats == 3, "two hearth seats + one piano seat")
	assert(
		seats[1].cf.LookVector.Z > 0.99 and seats[2].cf.LookVector.Z > 0.99,
		"hearth bench faces hearth"
	)
	assert(seats[3].cf.LookVector.X < -0.99, "piano bench faces piano")

	-- covers(): includes hill and stairs, excludes far points.
	local base = M.baseCFrame(cfg)
	assert(M.covers(cfg.Center, cfg), "covers hill center")
	assert(M.covers((base * CFrame.new(0, 0, cfg.StairStartZ)).Position, cfg), "covers stair foot")
	assert(not M.covers(Vector3.zero, cfg), "does not cover plaza")

	-- Non-overlap check against map bounds, plot lanes, Village, Lake, Market, SkyIslands, VillageHomes and Snowballs.
	local scenes = Config.Season.Scenes
	local taken = {
		{
			Config.Season.Village.Center,
			Config.Season.Village.Radius + (Config.Season.Village.SkipMargin or 8),
		},
		{ scenes.Lake.Center, scenes.Lake.SkipRadius },
		{ scenes.Market.Center, scenes.Market.SkipRadius },
		{ Config.Season.Islands.Deck.Center, Config.Season.Islands.SkipRadius },
	}
	-- Whole decor-skip disc (not just the ground samples) must clear every scene and the map edge.
	local checks = M.groundSamplePoints(base, cfg)
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis } do
		table.insert(checks, cfg.Center + dir * cfg.SkipHillRadius)
	end
	assert(
		ChristmasVillageLayout.isInsideMap(cfg.Center + Vector3.new(1, 0, 1) * cfg.SkipHillRadius),
		"skip disc stays inside map"
	)
	for _, zone in taken do
		assert(
			flatDist(cfg.Center, zone[1]) >= zone[2] + cfg.SkipHillRadius,
			"hill disc clears existing scene"
		)
	end
	for _, p in checks do
		assert(ChristmasVillageLayout.isInsideMap(p), "lodge footprint stays inside map")
		assert(not ChristmasVillageLayout.isNearPlotLane(p), "lodge footprint stays off plot lanes")
		assert(not VillageHomesLayout.covers(p), "lodge does not overlap VillageHomes")
		for _, zone in taken do
			assert(flatDist(p, zone[1]) >= zone[2], "lodge does not overlap existing scene")
		end
		for _, pile in Config.Season.Snowballs.Piles do
			assert(
				flatDist(p, pile) >= Config.Season.Snowballs.DecorSkipRadius,
				"lodge does not overlap snowball pile"
			)
		end
	end

	print("LodgeMath.spec: passed")
end
