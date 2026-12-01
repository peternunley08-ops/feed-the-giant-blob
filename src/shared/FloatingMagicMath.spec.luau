--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["FloatingMagicMath.spec"])()

local FloatingMagicMath = require(script.Parent.FloatingMagicMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return function()
	-- Timers: loops count up, the offset staggers, and the loop number steps at the boundary.
	local index, frac = FloatingMagicMath.cycle(100, 40, 0)
	assert(index == 2 and near(frac, 0.5), "cycle position wrong")
	local staggered, shifted = FloatingMagicMath.cycle(100, 40, 0.25)
	assert(staggered == 2 and near(shifted, 0.75), "offset did not shift the loop")
	local before = FloatingMagicMath.cycle(79.99, 40, 0)
	local after, start = FloatingMagicMath.cycle(80, 40, 0)
	assert(after == before + 1 and near(start, 0), "loop number did not step at the boundary")

	-- Fades: dark at both ends, full in the middle, half way through each edge.
	assert(FloatingMagicMath.fade(0, 0.1) == 0 and FloatingMagicMath.fade(1, 0.1) == 0, "ends lit")
	assert(FloatingMagicMath.fade(0.5, 0.1) == 1, "middle not full")
	assert(near(FloatingMagicMath.fade(0.05, 0.1), 0.5), "fade-in not linear")
	assert(near(FloatingMagicMath.fade(0.95, 0.1), 0.5), "fade-out not linear")

	-- Lantern count: the daylight floor, all lit at night, never fewer as it darkens.
	assert(FloatingMagicMath.activeCount(24, 0.25, 0) == 6, "daylight floor wrong")
	assert(FloatingMagicMath.activeCount(24, 0.25, 1) == 24, "night should light every lantern")
	assert(FloatingMagicMath.activeCount(24, 0.25, 5) == 24, "darkness above 1 not clamped")
	assert(FloatingMagicMath.activeCount(24, 0.25, -3) == 6, "darkness below 0 not clamped")
	local last = 0
	for step = 0, 20 do
		local count = FloatingMagicMath.activeCount(24, 0.25, step / 20)
		assert(count >= last, "count dropped as the sky darkened")
		last = count
	end

	assert(near(FloatingMagicMath.mix(2, 6, 0.25), 3), "mix wrong")

	-- Bob: stays inside its amplitude and the phase moves it off zero.
	assert(near(FloatingMagicMath.bob(0, 0, 3, 0.5), 0), "bob should start at zero")
	for step = 0, 50 do
		assert(math.abs(FloatingMagicMath.bob(step * 0.37, 1.2, 3, 0.4)) <= 3 + 1e-9, "bob too big")
	end
	assert(FloatingMagicMath.bob(0, math.pi / 2, 3, 0.5) > 2.99, "phase did not shift the bob")
end
