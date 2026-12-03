--!strict
-- How many consecutive upgrade levels can be bought at once. `costs[n]` is the price to reach
-- level n (as in Config.ArmCosts and the Foods Cost values); `level` is the level owned now.
-- Pure math for a future "Buy x5 / Buy max" button; the server must re-check every purchase.

local BulkBuyMath = {}

-- Returns (levelsBought, totalCost). Stops at the end of the cost table, at `maxCount`
-- (default unlimited) or when the next level is out of reach.
function BulkBuyMath.Plan(
	costs: { number },
	level: number,
	coins: number,
	maxCount: number?
): (number, number)
	local bought, total = 0, 0
	local limit = maxCount or math.huge
	while bought < limit do
		local cost = costs[level + bought + 1]
		if cost == nil or total + cost > coins then
			break
		end
		total += cost
		bought += 1
	end
	return bought, total
end

return table.freeze(BulkBuyMath)
