--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["SkyMoods.spec"])()

local SkyMoods = require(script.Parent.SkyMoods)
local Config = require(script.Parent.Config)

return function()
	local moods = Config.Season.Sky.Moods
	local hold, blend = 60, 25
	local slot = hold + blend
	local loop = slot * #moods
	local function at(now: number): (any, any, number)
		return SkyMoods.pick(moods, hold, blend, now)
	end
	local function brightness(now: number): number
		local a, b, alpha = at(now)
		return a.Brightness + (b.Brightness - a.Brightness) * alpha
	end

	assert(#moods == 5, "five moods")
	for i, mood in moods do
		local a, b, alpha = at((i - 1) * slot + hold / 2)
		assert(a == mood and alpha == 0, "mood " .. i .. " is reached and held")
		assert(b == moods[i % #moods + 1], "mood " .. i .. " blends into the next one")
	end
	assert(select(1, at(0)) == select(1, at(loop)), "the loop wraps")
	assert(select(1, at(-slot)) == moods[#moods], "negative time wraps backwards")
	for step = 0, loop * 4 do
		local alpha = select(3, at(step * 0.5))
		assert(alpha >= 0 and alpha <= 1, "alpha stays in 0..1")
	end
	-- Smoothstep, not linear: a quarter of the way through a blend is 0.25^2 * (3 - 0.5).
	assert(select(3, at(hold + blend / 4)) == 0.15625, "a quarter into a blend eases to 0.15625")
	for i = 1, #moods do
		-- Both edges of each blend: hold -> blend and blend -> next hold.
		for _, boundary in { (i - 1) * slot + hold, i * slot } do
			assert(
				math.abs(brightness(boundary - 1e-6) - brightness(boundary + 1e-6)) < 1e-4,
				"no jump at a boundary"
			)
		end
	end
	local sky = Config.Season.Sky
	assert(
		sky.Aurora.CenterTransparency >= 0.3 and sky.Aurora.CenterTransparency <= 0.45,
		"aurora center transparency is visibly glowing"
	)
	assert(sky.Aurora.BrightnessScale > 1.3, "aurora brightness raised above faint default")
	assert(
		sky.Edge.DriftCount >= 4 and sky.Edge.PineCount >= 4,
		"edge snowbank and pine ring cover each side"
	)
	assert(sky.MountainHeightMax < 80, "mountain ring stays low enough to show the winter sky")
	print("SkyMoods.spec: 11 passed")
end
