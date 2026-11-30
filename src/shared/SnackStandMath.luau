--!strict

local Config = require(script.Parent.Config)

local SnackStandMath = {}

function SnackStandMath.WindowIndex(now: number): number
	return math.floor(now / Config.SnackStandRestockSeconds)
end

function SnackStandMath.NextRestockAt(now: number): number
	return (SnackStandMath.WindowIndex(now) + 1) * Config.SnackStandRestockSeconds
end

function SnackStandMath.GetSpecial(id: string)
	for _, special in Config.SnackSpecials do
		if special.Id == id then
			return special
		end
	end
	local burger = Config.Referrals.BuddyBurger
	return if id == burger.Id then burger else nil
end

function SnackStandMath.StockForWindow(windowIndex: number): { string }
	local random = Random.new(windowIndex)
	local stock = {}
	for slot = 1, Config.SnackStandSlots do
		local roll = random:NextInteger(1, 100)
		for _, special in Config.SnackSpecials do
			roll -= special.Chance
			if roll <= 0 then
				stock[slot] = special.Id
				break
			end
		end
	end
	return stock
end

function SnackStandMath.Price(specialId: string, foodLevel: number): number
	local special = assert(SnackStandMath.GetSpecial(specialId), "Unknown snack special")
	local food = Config.Foods[foodLevel]
	return math.max(if food then food.Cost else 0, Config.SnackStandMinBaseCost)
		* special.PriceMultiplier
end

return table.freeze(SnackStandMath)
