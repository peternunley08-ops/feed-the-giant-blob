--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SkyIslandsMath.spec"])()

local Config = require(script.Parent.Config)
local ChristmasVillageLayout = require(script.Parent.ChristmasVillageLayout)
local SkyIslandsMath = require(script.Parent.SkyIslandsMath)

return function()
	local cfg = Config.Season.Islands
	local s = cfg.Stones
	local deck = cfg.Deck
	local stones = SkyIslandsMath.spiralStones({
		center = deck.Center,
		count = s.Count,
		startY = s.StartY,
		endY = deck.Center.Y,
		startRadius = s.Radius,
		endRadius = s.EndRadius,
		startAngle = s.StartAngle,
		turns = s.Turns,
	})

	assert(#stones == s.Count and #stones >= 12 and #stones <= 18, "12-18 stepping stones")
	for i = 2, #stones do
		assert(stones[i].position.Y > stones[i - 1].position.Y, "stones strictly ascend")
	end

	local ok, reason = SkyIslandsMath.isJumpable(
		stones,
		deck.Center,
		deck.Radius,
		s.StoneWidth,
		s.MaxJumpUp,
		s.MaxJumpAcross
	)
	assert(ok, "Config spiral must be jumpable: " .. tostring(reason))

	-- Rejects an unreachable tall step and an unreachable wide gap.
	local tooTall = SkyIslandsMath.spiralStones({
		center = Vector3.new(0, 60, 0),
		count = 4,
		startY = 2,
		endY = 60,
		startRadius = 15,
		endRadius = 15,
		startAngle = 0,
		turns = 0.5,
	})
	assert(
		not SkyIslandsMath.isJumpable(tooTall, Vector3.new(0, 60, 0), 12, 5, 6, 10.5),
		"rejects tall step"
	)
	local tooWide = SkyIslandsMath.spiralStones({
		center = Vector3.new(0, 20, 0),
		count = 6,
		startY = 2,
		endY = 20,
		startRadius = 30,
		endRadius = 30,
		startAngle = 0,
		turns = 1.5,
	})
	assert(
		not SkyIslandsMath.isJumpable(tooWide, Vector3.new(0, 20, 0), 12, 5, 6, 10.5),
		"rejects wide gap"
	)

	-- Pentatonic pitches strictly rise and double every octave (#PentatonicSteps stones).
	local prevPitch = 0
	for i = 1, #stones do
		local pitch = SkyIslandsMath.pentatonicPitch(i, s.ChimeBaseSpeed, s.PentatonicSteps)
		assert(pitch > prevPitch, "pentatonic pitch ascends")
		prevPitch = pitch
	end
	local p1 = SkyIslandsMath.pentatonicPitch(1, s.ChimeBaseSpeed, s.PentatonicSteps)
	local p6 =
		SkyIslandsMath.pentatonicPitch(1 + #s.PentatonicSteps, s.ChimeBaseSpeed, s.PentatonicSteps)
	assert(math.abs(p6 - p1 * 2) < 1e-6, "octave doubles PlaybackSpeed")

	-- All islands and stepping stones sit inside the map, clear of plot lanes and SkyLap (r = 78).
	local allCenters: { Vector3 } = { deck.Center }
	for _, small in cfg.Small do
		table.insert(allCenters, small.Center)
	end
	for _, pos in allCenters do
		assert(pos.Y >= 25 and pos.Y <= 55, "island height in 25..55")
		assert(ChristmasVillageLayout.isInsideMap(pos), "island inside map")
		assert(not ChristmasVillageLayout.isNearPlotLane(pos), "island clear of plot lanes")
		assert(Vector3.new(pos.X, 0, pos.Z).Magnitude > 110, "island clear of SkyLap")
	end
	for _, slot in stones do
		assert(ChristmasVillageLayout.isInsideMap(slot.position), "stone inside map")
		assert(
			not ChristmasVillageLayout.isNearPlotLane(slot.position),
			"stone clear of plot lanes"
		)
	end

	print("SkyIslandsMath.spec: passed")
end
