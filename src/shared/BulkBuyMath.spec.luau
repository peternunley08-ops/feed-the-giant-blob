--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BulkBuyMath.spec"])()

local BulkBuyMath = require(script.Parent.BulkBuyMath)

return function()
	local costs = { 0, 100, 800, 5000, 30000 } -- price to reach level 1..5
	local count, total = BulkBuyMath.Plan(costs, 1, 1000, nil)
	assert(count == 2 and total == 900, "100 + 800 fit in 1000 coins")
	count, total = BulkBuyMath.Plan(costs, 1, 1000, 1)
	assert(count == 1 and total == 100, "the cap limits the count")
	count, total = BulkBuyMath.Plan(costs, 1, 50, nil)
	assert(count == 0 and total == 0, "too poor to buy anything")
	count, total = BulkBuyMath.Plan(costs, 1, 1e9, nil)
	assert(count == 4 and total == 35900, "stops at the last level")
	count, total = BulkBuyMath.Plan(costs, 5, 1e9, nil)
	assert(count == 0 and total == 0, "already maxed")
	print("BulkBuyMath.spec: passed")
end
