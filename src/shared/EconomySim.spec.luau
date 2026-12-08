--!strict
-- Studio command bar (prints the milestone table too):
-- require(game.ReplicatedStorage.Shared["EconomySim.spec"])()

local EconomySim = require(script.Parent.EconomySim)

return function()
	local result = EconomySim.Run(3600)
	assert(result.Pops > 0, "an hour of play pops at least once")
	local first = result.TierSeconds[1]
	assert(first ~= nil and first <= 60, "the first POP is fast (under a minute)")
	local last = 0
	for tier = 1, 6 do
		local at = result.TierSeconds[tier]
		if at then
			assert(at >= last, "tiers are reached in order")
			last = at
		end
		print(
			string.format(
				"tier %d first POP at %s s",
				tier,
				if at then string.format("%.0f", at) else "not reached in 1h"
			)
		)
	end
	print(string.format("1h: %d pops, %d coins banked", result.Pops, result.Coins))
	assert(EconomySim.Run(10).Seconds >= 10, "the run covers the requested time")
	print("EconomySim.spec: passed")
end
