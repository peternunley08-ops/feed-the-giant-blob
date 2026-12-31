--!strict
local ThrowPose = require(script.Parent.ThrowPose)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

return function()
	local life = Config.BlobLife
	assert(
		life.ThrowSeconds > 0 and life.ThrowSeconds <= math.min(table.unpack(Config.ArmCooldowns)),
		"Finish before the next throw"
	)
	assert(life.ThrowPeak > 0 and life.ThrowPeak < 1, "Peak must be inside swing")
	assert(ThrowPose.Weight(0) == 0 and ThrowPose.Weight(1) == 0, "Start and end at rest")
	assert(ThrowPose.Weight(life.ThrowPeak) == 1, "Reach full extension")
	assert(math.abs(ThrowPose.Weight(life.ThrowPeak / 2) - 0.5) < 0.001, "Smooth rise")
	assert(math.abs(ThrowPose.Weight((1 + life.ThrowPeak) / 2) - 0.5) < 0.001, "Smooth recovery")
end
