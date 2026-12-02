--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SkyLapMath.spec"])()

local Config = require(script.Parent.Config)
local SkyLapMath = require(script.Parent.SkyLapMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

return function()
	local segments = Config.SkyLap.ArchSegments
	local layout = SkyLapMath.archLayout(18, 12, segments)
	assert(near(layout.radius, 9), "arch radius should match half gate width")
	assert(near(layout.centerY, -3), "arch center should put crown flush with gate top")
	assert(near(layout.legHeight, 3), "legs should reach the bottom of the gate")
	assert(#layout.joints == segments + 1, "joint count wrong")
	assert(near(layout.joints[1].X, 9) and near(layout.joints[1].Y, -3), "right springline wrong")
	assert(
		near(layout.joints[#layout.joints].X, -9) and near(layout.joints[#layout.joints].Y, -3),
		"left springline wrong"
	)
	local topY = -math.huge
	for _, joint in layout.joints do
		topY = math.max(topY, joint.Y)
	end
	assert(topY <= 6 + 1e-4 and topY > 5.5, "arch crown should stay flush with gate top")

	-- Course visibility: hidden from plots and PlazaSpawn, visible near Gate 1 or while flying.
	local gate1 = Vector3.new(0, 6, 78)
	local dist = Config.SkyLap.ShowDistance
	assert(not SkyLapMath.shouldShow(nil, gate1, dist, false), "missing root stays hidden")
	assert(
		not SkyLapMath.shouldShow(Vector3.new(0, 4, 31), gate1, dist, false),
		"PlazaSpawn should stay clean"
	)
	assert(
		not SkyLapMath.shouldShow(Vector3.new(0, 4, 120), gate1, dist, false),
		"closest plot pad edge should stay clean"
	)
	assert(
		not SkyLapMath.shouldShow(Vector3.new(128, 4, 0), gate1, dist, false),
		"plot PopButton should stay clean"
	)
	assert(
		SkyLapMath.shouldShow(Vector3.new(0, 4, 40), gate1, dist, false),
		"plaza south edge should reveal the start arch"
	)
	assert(
		SkyLapMath.shouldShow(Vector3.new(0, 40, -78), gate1, dist, true),
		"active lap should stay visible at the far gate"
	)
	assert(
		SkyLapMath.shouldShow(nil, nil, dist, true),
		"active lap stays visible even if gate 1 is missing"
	)
	print("SkyLapMath.spec: 12 passed")
end
