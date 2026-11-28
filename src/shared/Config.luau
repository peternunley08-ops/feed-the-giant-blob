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
	-- The pop ladder, one entry per BlobTiers entry. Tier 6 repeats until rebirth.
	-- PopMassByTier: mass to fill the blob. Tier 1 is 20 Apples, so the first POP is fast.
	-- MaxScaleByTier: blob height multiplier when full, so small blobs still grow visibly.
	-- PopPayoutByTier: fixed coins paid by the POP (tier 1 pays for the Burger).
	PopMassByTier = { 20, 300, 2500, 15000, 80000, 400000 },
	MaxScaleByTier = { 4, 7, 9, 11, 13, 14 },
	PopPayoutByTier = { 75, 600, 5000, 30000, 160000, 800000 },
	-- Tiers up to this one show the bar as "n/goal"; higher tiers show a percent.
	PopBarCountMaxTier = 1,
	TierCoinBonus = 0.5,
	PopSplashShare = 0.05,
	PopSplashRadius = 80,
	BlobBaseSize = 6,
	FeedRange = 60,
	AimConeDegrees = 35,
	CooldownTolerance = 0.05,
	HelperCoinShare = 0.5,
	SnackStormSeconds = 60,
	SnackStormMassMultiplier = 3,
	CoinPileIncomeSeconds = 300,
	AutoThrowRequiresOnPlot = true,
	DailyRewards = { 100, 250, 500, 1000, 2000, 4000, 8000 },

	-- Snack-While-Away (F3): an offline blob fills from empty to full (PopMass) in
	-- OfflineFillHours. Offline time past that adds nothing, and no coins are earned offline.
	OfflineFillHours = 4,
	-- Away time shorter than this shows no welcome-back card.
	OfflineCardMinSeconds = 60,
	-- How often the server writes LastOnline into the profile (it is also written on leave).
	OfflineStampSeconds = 60,
	-- The card's "away for" text stops counting here (30 days).
	OfflineShownMaxSeconds = 30 * 24 * 3600,

	LeaderboardHudRows = 3,
	LeaderboardWriteSeconds = 60,
	LeaderboardRefreshSeconds = 120,
	LeaderboardPollSeconds = 1,
	LeaderboardRetryAttempts = 3,
	LeaderboardRetrySeconds = 1,
	LeaderboardBudgetReserve = 1,
	LeaderboardShutdownSeconds = 25,

	-- Hint order: throw -> fill the bar (full ~13 s) -> POP (~25 s) -> buy the Burger (~32 s).
	-- Each number is the longest a hint waits; a hint moves on early once the player does it.
	TutorialReachBlobSeconds = 20,
	TutorialThrowSeconds = 6,
	TutorialBarSeconds = 15,
	TutorialPopSeconds = 15,
	TutorialBuySeconds = 20,
	TutorialFriendsSeconds = 4,
	TutorialMinHintSeconds = 2,
}

for _, food in Config.Foods do
	table.freeze(food)
end
table.freeze(Config.Foods)
table.freeze(Config.ArmCooldowns)
table.freeze(Config.ArmCosts)
table.freeze(Config.BlobTiers)
table.freeze(Config.PopMassByTier)
table.freeze(Config.MaxScaleByTier)
table.freeze(Config.PopPayoutByTier)
table.freeze(Config.DailyRewards)

return table.freeze(Config)
