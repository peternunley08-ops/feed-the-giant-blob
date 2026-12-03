--!strict
-- Zero disables an entry: skip it when registering products or showing purchase prompts.

local PurchaseConfig = {
	Products = table.freeze({
		SnackStorm = 3738788399,
		CoinPile = 3738788363,
		PartyPopper = 3738788404,
	}),
	Passes = table.freeze({
		DoubleCoins = 2107949477,
		AutoThrower = 2109334437,
		BlobPassPremium = 2104115960,
	}),
	-- Direct-purchase plot themes for the Wardrobe (never random). Zero keeps them disabled.
	Themes = table.freeze({
		GalaxyTheme = 2108932613,
		SunsetTheme = 2109562376,
	}),
	-- Coin packs (developer products). Keys match Config.CoinPacks entries.
	CoinPacks = table.freeze({
		SnackBag = 3738788410,
		CoinBucket = 3738788418,
		TreasureChest = 3738788422,
	}),
}

return table.freeze(PurchaseConfig)
