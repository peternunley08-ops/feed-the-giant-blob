--!strict
-- Every tunable number lives here. Change values here, not in game code.

local Config = {
	StartingCash = 0,
	PlotsPerServer = 8,
	Foods = {
		{ Id = "Apple", Mass = 1, Coins = 1, Cost = 0 },
		{ Id = "Burger", Mass = 3, Coins = 3, Cost = 60 },
		{ Id = "Pizza", Mass = 8, Coins = 8, Cost = 600 },
		{ Id = "Cake", Mass = 20, Coins = 20, Cost = 4000 },
		{ Id = "Rainbow Donut", Mass = 50, Coins = 50, Cost = 20000 },
		{ Id = "Galaxy Sundae", Mass = 120, Coins = 120, Cost = 120000 },
	},
	ArmCooldowns = { 0.5, 0.42, 0.35, 0.3, 0.25 },
	ArmCosts = { 0, 100, 800, 5000, 30000 },
	BlobTiers = { "Green", "Blue", "Pink", "Gold", "Galaxy", "Rainbow" },
	PopMassBase = 1500,
	PopMassGrowth = 3,
	TierCoinBonus = 0.5,
	PopCoinsPerMass = 0.5,
	PopSplashShare = 0.05,
	PopSplashRadius = 80,
	BlobBaseSize = 6,
	BlobMaxScale = 14,
	FeedRange = 60,
	AimConeDegrees = 35,
	CooldownTolerance = 0.05,
	HelperCoinShare = 0.5,
	SnackStormSeconds = 60,
	SnackStormMassMultiplier = 3,
	CoinPileIncomeSeconds = 300,
	AutoThrowRequiresOnPlot = true,
	DailyRewards = { 100, 250, 500, 1000, 2000, 4000, 8000 },

	LeaderboardHudRows = 3,
	LeaderboardWriteSeconds = 60,
	LeaderboardRefreshSeconds = 120,
	LeaderboardPollSeconds = 1,
	LeaderboardRetryAttempts = 3,
	LeaderboardRetrySeconds = 1,
	LeaderboardBudgetReserve = 1,
	LeaderboardShutdownSeconds = 25,

	TutorialReachBlobSeconds = 20,
	TutorialThrowSeconds = 6,
	TutorialBuySeconds = 40,
	TutorialBarSeconds = 6,
	TutorialPopSeconds = 6,
	TutorialMinHintSeconds = 2,

	-- Blob Wardrobe (M23). Names are built from these preset words only; no free text ever.
	NamePrefixes = {
		"Sir",
		"Little",
		"Captain",
		"Princess",
		"Big",
		"Baby",
		"Professor",
		"Chef",
		"Sunny",
		"Bouncy",
	},
	NameSuffixes = {
		"Wobble",
		"Gloop",
		"Jiggles",
		"Puddin",
		"Squish",
		"Bloop",
		"Mochi",
		"Sprinkle",
		"Noodle",
		"Puff",
	},
	Wardrobe = {
		-- Free items are owned by everyone. Others are granted by other systems via Wardrobe.Grant.
		Hats = {
			{ Id = "Sprout", Name = "Sprout", Free = true },
			{ Id = "StreakStar", Name = "Streak Star" },
			{ Id = "BuddyCap", Name = "Buddy Cap" },
			{ Id = "GlitterBow", Name = "Glitter Bow" },
			{ Id = "Crown", Name = "Crown" },
			{ Id = "ChefHat", Name = "Chef Hat" },
			{ Id = "PropellerCap", Name = "Propeller Cap" },
			{ Id = "Flower", Name = "Flower" },
			{ Id = "PartyHat", Name = "Party Hat" },
		},
		-- Robux themes name a PurchaseConfig.Themes key; id 0 there keeps them disabled.
		Themes = {
			{ Id = "Classic", Name = "Classic", Free = true },
			{ Id = "Candy", Name = "Candy", Free = true, Color = Color3.fromRGB(255, 170, 210) },
			{
				Id = "Galaxy",
				Name = "Galaxy",
				Robux = "GalaxyTheme",
				Color = Color3.fromRGB(70, 45, 130),
			},
			{
				Id = "Sunset",
				Name = "Sunset",
				Robux = "SunsetTheme",
				Color = Color3.fromRGB(255, 140, 80),
			},
		},
	},
}

for _, food in Config.Foods do
	table.freeze(food)
end
table.freeze(Config.Foods)
table.freeze(Config.ArmCooldowns)
table.freeze(Config.ArmCosts)
table.freeze(Config.BlobTiers)
table.freeze(Config.DailyRewards)
table.freeze(Config.NamePrefixes)
table.freeze(Config.NameSuffixes)
for _, list in { Config.Wardrobe.Hats, Config.Wardrobe.Themes } do
	for _, item in list do
		table.freeze(item)
	end
	table.freeze(list)
end
table.freeze(Config.Wardrobe)

return table.freeze(Config)
