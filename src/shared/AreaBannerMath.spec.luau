--!strict

local AreaBannerMath = require(script.Parent.AreaBannerMath)

return function()
	local step = AreaBannerMath.step
	local state, show = step(nil, "BlobPlaza", 0, 0.5)
	assert(not show, "spawn stays quiet")
	state, show = step(state, "SunnyHills", 0.25, 0.5)
	assert(not show, "first sample starts the debounce")
	state = step(state, "BlobPlaza", 0.5, 0.5)
	state = step(state, "SunnyHills", 0.75, 0.5)
	state, show = step(state, "SunnyHills", 1, 0.5)
	assert(not show, "returning to the plaza resets the timer")
	state, show = step(state, "SunnyHills", 1.25, 0.5)
	assert(show and state.area == "SunnyHills", "stable area triggers once")
	state, show = step(state, "SunnyHills", 1.5, 0.5)
	assert(not show, "staying in the area stays quiet")
end
