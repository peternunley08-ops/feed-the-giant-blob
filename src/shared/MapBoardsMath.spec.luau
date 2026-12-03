--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["MapBoardsMath.spec"])()

local Config = require(script.Parent.Config)
local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local LodgeMath = require(script.Parent.LodgeMath)
local MapBoardsMath = require(script.Parent.MapBoardsMath)
local WorldMath = require(script.Parent.WorldMath)

local GATE_HALF_WIDTH = 6.3 -- WorldGates crossbar is 12.6 wide

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

return function()
	local CFG = Config.MapBoards
	local spots = MapBoardsMath.Spots()
	assert(#spots == 6 + WorldMath.Count() - 1, "every board and prop has a spot")

	-- Board edges (and every prop, which is smaller) stay off plots, worlds, stairs and piles.
	local half = CFG.BoardSize.X / 2
	for _, spot in spots do
		for _, x in { -half, 0, half } do
			local p = (spot.cframe * CFrame.new(x, 0, 0)).Position
			assert(ChristmasVillageLayout.isInsideMap(p), spot.id .. " stays inside the map")
			assert(not ChristmasVillageLayout.isNearPlotLane(p), spot.id .. " stays off plot lanes")
			assert(
				not LodgeMath.covers(p, Config.Season.Lodge),
				spot.id .. " clears the lodge hill"
			)
			assert(
				not LodgeMath.covers(p, Config.Worlds.CandyCliffs),
				spot.id .. " clears Candy Cliffs"
			)
			assert(
				not LodgeMath.covers(p, Config.Worlds.BubbleLagoon),
				spot.id .. " clears Bubble Lagoon"
			)
			for _, pile in Config.Season.Snowballs.Piles do
				assert(
					flatDist(p, pile) >= Config.Season.Snowballs.DecorSkipRadius,
					spot.id .. " clears snowball piles"
				)
			end
		end
	end

	-- Plaza spots sit between the 45° paths and away from the leaderboards and update sign.
	local taken = {
		Config.PlazaLeaderboards.PopsPosition,
		Config.PlazaLeaderboards.SizePosition,
		MapBoardsMath.PlazaCFrame(67.5).Position, -- update sign
	}
	for _, degrees in CFG.Angles do
		assert(math.abs(degrees % 45 - 22.5) < 1e-6, "plaza spot is between two paths")
		local p = MapBoardsMath.PlazaCFrame(degrees).Position
		for _, other in taken do
			assert(flatDist(p, other) >= 14, "plaza spot clears the leaderboards and update sign")
		end
	end
	for i, a in spots do
		for j = i + 1, #spots do
			assert(
				flatDist(a.cframe.Position, spots[j].cframe.Position) >= CFG.FunSideStuds * 2 - 1e-6,
				a.id .. " and " .. spots[j].id .. " do not overlap"
			)
		end
	end

	-- Gate boards stand outside the arch, on the side players walk up from.
	assert(CFG.GateSideStuds - half > GATE_HALF_WIDTH, "gate board clears the arch")
	local sky = WorldMath.GateCFrame("SkyIslands")
	local skyBoard = MapBoardsMath.GateBoardCFrame("SkyIslands")
	assert(sky and skyBoard, "Sky Islands gate board exists")
	assert(skyBoard.LookVector:Dot(sky.LookVector) > 0.99, "gate board faces arriving players")
	assert(MapBoardsMath.GateBoardCFrame("Nowhere") == nil, "unknown world has no board")

	-- Bell ring: reach and cooldown.
	local bell = MapBoardsMath.BellCFrame().Position
	assert(MapBoardsMath.CanRing(bell, nil, 0), "first ring at the bell works")
	assert(not MapBoardsMath.CanRing(nil, nil, 0), "no character, no ring")
	assert(
		not MapBoardsMath.CanRing(bell + Vector3.new(CFG.BellReach + 1, 0, 0), nil, 0),
		"too far away"
	)
	assert(not MapBoardsMath.CanRing(bell, 100, 100 + CFG.BellCooldownSeconds / 2), "cooldown")
	assert(MapBoardsMath.CanRing(bell, 100, 100 + CFG.BellCooldownSeconds), "cooldown ends")

	print("MapBoardsMath.spec: passed")
end
