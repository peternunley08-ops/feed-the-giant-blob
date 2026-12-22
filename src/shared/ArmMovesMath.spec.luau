--!strict

local ArmMovesMath = require(script.Parent.ArmMovesMath)
local Config = require(script.Parent.Config)

return function()
	local settings = Config.ArmMoves
	for name, move in { Throw = settings.Throw, Cheer = settings.Cheer } do
		local keys = move.Keys
		assert(keys[1][1] == 0 and keys[#keys][1] == 1, name .. " keys cover the whole move")
		for index = 2, #keys do
			assert(keys[index][1] > keys[index - 1][1], name .. " keys run forward in time")
		end
		for step = 0, 100 do
			local angle = ArmMovesMath.sample(keys, step / 100)
			assert(angle >= 0 and angle <= 180, name .. " stays within the shoulder's range")
		end
		assert(ArmMovesMath.weight(0, settings.BlendIn, settings.BlendOut) == 0, "starts at rest")
		assert(ArmMovesMath.weight(1, settings.BlendIn, settings.BlendOut) == 0, "ends at rest")
		assert(ArmMovesMath.weight(0.5, settings.BlendIn, settings.BlendOut) == 1, "full mid-move")
	end
	-- The arm has to be back down before the fastest arm level can throw again.
	local fastest = math.huge
	for _, cooldown in Config.ArmCooldowns do
		fastest = math.min(fastest, cooldown)
	end
	assert(settings.Throw.MinSeconds <= fastest, "a throw fits the fastest cooldown")
end
