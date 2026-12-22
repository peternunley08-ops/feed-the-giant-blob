--!strict
-- Progression simulator for balance work (not used in play). A player feeds as fast as the arm
-- allows and always buys the cheapest next upgrade (a better food or a faster arm) the moment
-- it is affordable. Simplified on purpose: no boosts, mutations, plots, Mega POP or walking time.
-- Use it to see how long each tier takes before and after changing Config numbers.

local Config = require(script.Parent.Config)

export type Result = {
	TierSeconds: { number }, -- time the player first pops at tier 1..N (nil entries are missing)
	Pops: number,
	Coins: number,
	Seconds: number,
}

local EconomySim = {}

function EconomySim.Run(maxSeconds: number): Result
	local foods = Config.Foods
	local cooldowns = Config.ArmCooldowns
	local armCosts = Config.ArmCosts
	local tierCount = #Config.PopMassByTier

	local time, coins, mass = 0, 0, 0
	local food, arm, tier, pops = 1, 1, 1, 0
	local tierSeconds: { number } = {}

	while time < maxSeconds do
		-- Buy the cheapest next upgrade while affordable.
		while true do
			local nextFood = foods[food + 1]
			local nextArm = armCosts[arm + 1]
			local foodCost = if nextFood then nextFood.Cost else math.huge
			local armCost = nextArm or math.huge
			if foodCost <= armCost and foodCost <= coins then
				coins -= foodCost
				food += 1
			elseif armCost < foodCost and armCost <= coins then
				coins -= armCost
				arm += 1
			else
				break
			end
		end
		mass += foods[food].Mass
		coins += foods[food].Coins
		time += cooldowns[arm]
		if mass >= Config.PopMassByTier[tier] then
			mass = 0
			coins += Config.PopPayoutByTier[tier]
			pops += 1
			if tierSeconds[tier] == nil then
				tierSeconds[tier] = time
			end
			tier = math.min(tier + 1, tierCount)
		end
	end
	return { TierSeconds = tierSeconds, Pops = pops, Coins = coins, Seconds = time }
end

return table.freeze(EconomySim)
