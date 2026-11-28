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

	-- Preset Blob Shouts (M5.5). Players pick one of these; free text is never sent.
	Shouts = {
		Messages = {
			"Feed me! 🍔",
			"POP time! 💥",
			"Nibblet! 👀",
			"Thanks! 💛",
			"3, 2, 1…",
			"Wow! ✨",
		},
		CooldownSeconds = 2,
		ShowSeconds = 3,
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
table.freeze(Config.Shouts.Messages)
table.freeze(Config.Shouts)

return table.freeze(Config)
