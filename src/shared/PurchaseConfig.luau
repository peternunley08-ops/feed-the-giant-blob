--!strict
-- Zero disables an entry: skip it when registering products or showing purchase prompts.

local PurchaseConfig = {
	Products = table.freeze({
		SnackStorm = 0,
		CoinPile = 0,
		PartyPopper = 0,
	}),
	Passes = table.freeze({
		DoubleCoins = 0,
		AutoThrower = 0,
	}),
}

return table.freeze(PurchaseConfig)
