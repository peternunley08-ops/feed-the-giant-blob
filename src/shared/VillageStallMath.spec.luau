--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["VillageStallMath.spec"])()

local VillageStallMath = require(script.Parent.VillageStallMath)

return function()
	local cookieCoins = VillageStallMath.cookieCoins
	assert(cookieCoins(1, 10, 20, 120) == 20, "starts at the configured minimum")
	assert(cookieCoins(4, 10, 20, 120) == 40, "scales with the blob tier")
	assert(cookieCoins(50, 10, 20, 120) == 120, "stops at the configured maximum")
	assert(cookieCoins(0 / 0, 10, 20, 120) == 20, "invalid tier falls back to tier one")
	print("VillageStallMath.spec: 4 passed")
end
