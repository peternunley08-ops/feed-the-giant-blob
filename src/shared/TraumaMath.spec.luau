--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["TraumaMath.spec"])()

local TraumaMath = require(script.Parent.TraumaMath)

return function()
	assert(TraumaMath.Add(0.9, 0.5) == 1, "trauma caps at 1")
	assert(TraumaMath.Add(0.2, -1) == 0.2, "negative hits are ignored")
	assert(TraumaMath.Decay(0.5, 1, 0.25) == 0.25, "drains per second")
	assert(TraumaMath.Decay(0.1, 1, 1) == 0, "never below 0")
	assert(TraumaMath.Shake(0.5) == 0.25, "shake is trauma squared")
	assert(TraumaMath.Shake(2) == 1, "shake clamps")

	local milestones = { [10] = 0.2, [25] = 0.3, [50] = 0.5 }
	assert(TraumaMath.ComboCrossed(9, 10, milestones) == 10, "crossing 10")
	assert(TraumaMath.ComboCrossed(10, 11, milestones) == nil, "already past 10")
	assert(TraumaMath.ComboCrossed(8, 30, milestones) == 25, "a jump picks the highest crossed")
	assert(TraumaMath.ComboCrossed(0, 5, milestones) == nil, "no milestone")
	print("TraumaMath.spec passed")
end
