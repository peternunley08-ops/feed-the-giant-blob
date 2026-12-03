--!strict
-- Self-check for the race timing window (issue #337).
-- Run in Studio: require(game.ReplicatedStorage.Shared["HomeRaceMath.spec"])()

local Config = require(script.Parent.Config)
local HomeAreasLayout = require(script.Parent.HomeAreasLayout)
local HomeRaceMath = require(script.Parent.HomeRaceMath)

return function()
	local race = Config.HomeAreas.Race
	local min, max = race.MinSeconds, race.MaxSeconds
	assert(min > 0 and max > min, "race window is positive")
	assert(HomeRaceMath.runTime(nil, 100, min, max) == nil, "no start, no prize")
	assert(HomeRaceMath.runTime(100, 100 + min / 2, min, max) == nil, "too fast")
	assert(HomeRaceMath.runTime(100, 100 + max + 1, min, max) == nil, "too slow")
	assert(HomeRaceMath.runTime(100, 104, min, max) == 4, "a real run counts")
	assert(HomeRaceMath.runTime(100, 100 + min, min, max) == min, "edges count")

	local area = assert(HomeAreasLayout.byId(race.Id), "race area exists")
	assert(race.StartOffset.Magnitude < area.Radius, "start flag on the track floor")
	local gap = (race.StartOffset - area.PromptOffset).Magnitude
	assert(gap > 2 * Config.Season.Village.StallPromptDistance, "start and finish prompts apart")
end
