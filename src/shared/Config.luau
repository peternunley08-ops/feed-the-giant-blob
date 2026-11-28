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
	-- POP Mutations (M11, free only — never sold for Robux or coins).
	-- Odds sum to 100. After LuckyMeterPops consecutive "None" POPs, the next POP guarantees a mutation.
	Mutations = {
		{ Id = "None", Odds = 70, PayoutMultiplier = 1 },
		{ Id = "Sparkly", Odds = 12, PayoutMultiplier = 1.5 },
		{ Id = "Jelly", Odds = 8, PayoutMultiplier = 2 },
		{ Id = "Frosty", Odds = 6, PayoutMultiplier = 2.5 },
		{ Id = "Bubbly", Odds = 3.5, PayoutMultiplier = 3 },
		{ Id = "Starry", Odds = 0.5, PayoutMultiplier = 10 },
	},
	LuckyMeterPops = 10,
	TierCoinBonus = 0.5,
	PopSplashShare = 0.05,
	PopSplashRadius = 80,

	-- Blob Babies (M19): eggs and hatching are free.
	EggEveryPops = 5,
	EggHatchSeconds = 600,
	MaxPendingEggs = 6,
	BabySlots = 3,
	BabyRarities = table.freeze({
		table.freeze({
			Id = "Common",
			Odds = 60,
			Babies = table.freeze({ "Dewdrop", "Puddle", "Sprout" }),
			IntervalSeconds = 4,
			MassShare = 0.25,
			PopPayoutBonus = 0,
		}),
		table.freeze({
			Id = "Uncommon",
			Odds = 25,
			Babies = table.freeze({ "Gumball", "Fizzlet" }),
			IntervalSeconds = 3,
			MassShare = 0.3,
			PopPayoutBonus = 0,
		}),
		table.freeze({
			Id = "Rare",
			Odds = 10,
			Babies = table.freeze({ "Mochi", "Glimmer" }),
			IntervalSeconds = 2.5,
			MassShare = 0.35,
			PopPayoutBonus = 0.05,
		}),
		table.freeze({
			Id = "Epic",
			Odds = 4,
			Babies = table.freeze({ "Bubblebuns", "Starbit" }),
			IntervalSeconds = 2,
			MassShare = 0.4,
			PopPayoutBonus = 0.1,
		}),
		table.freeze({
			Id = "Legendary",
			Odds = 1,
			Babies = table.freeze({ "Nova Bean" }),
			IntervalSeconds = 1.5,
			MassShare = 0.5,
			PopPayoutBonus = 0.2,
		}),
	}),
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
for _, mutation in Config.Mutations do
	table.freeze(mutation)
end
table.freeze(Config.Mutations)
table.freeze(Config.DailyRewards)

return table.freeze(Config)
