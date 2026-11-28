--!strict
-- Every tunable number lives here. Change values here, not in game code.

type SnackSpecial = {
	Id: string,
	Name: string,
	Chance: number,
	Kind: string,
	Charges: number?,
	DurationSeconds: number?,
	Multiplier: number,
	PriceMultiplier: number,
}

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

	-- LiveOps (M10). Every weekly publish: bump Version, set LiveOps.ReleasedOn to the
	-- Pacific date of the publish, and rewrite LiveOps.WhatsNew.
	Version = "0.10.0",
	-- M13 Snack Stand
	SnackStandRestockSeconds = 300,
	SnackStandSlots = 3,
	SnackBagMaxSlots = 4,
	SnackStandMinBaseCost = 20,
	ScheduleOffsetSeconds = 0,
	MaxMassMultiplier = 8,
	SnackSpecials = {
		table.freeze({
			Id = "CrunchyCarrot",
			Name = "Crunchy Carrot",
			Chance = 40,
			Kind = "MassCharges",
			Charges = 25,
			Multiplier = 2,
			PriceMultiplier = 2,
		}),
		table.freeze({
			Id = "FizzySoda",
			Name = "Fizzy Soda",
			Chance = 25,
			Kind = "CoinTimer",
			DurationSeconds = 30,
			Multiplier = 2,
			PriceMultiplier = 3,
		}),
		table.freeze({
			Id = "JellyJumbo",
			Name = "Jelly Jumbo",
			Chance = 18,
			Kind = "MassCharges",
			Charges = 10,
			Multiplier = 4,
			PriceMultiplier = 4,
		}),
		table.freeze({
			Id = "CometCupcake",
			Name = "Comet Cupcake",
			Chance = 12,
			Kind = "MassCharges",
			Charges = 3,
			Multiplier = 10,
			PriceMultiplier = 6,
		}),
		table.freeze({
			Id = "StarSprinkles",
			Name = "Star Sprinkles",
			Chance = 5,
			Kind = "NextPopDouble",
			Charges = 1,
			Multiplier = 2,
			PriceMultiplier = 10,
		}),
	} :: { SnackSpecial },
	LiveOps = {
		-- The sign counts down to the first update slot after this date. If no new build
		-- ships by then, it says "Update coming soon!" instead of a fake countdown.
		ReleasedOn = { Year = 2026, Month = 11, Day = 28 },
		-- Weekday: 1 = Sunday ... 7 = Saturday. Hours and minutes are Pacific time.
		UpdateTime = { Weekday = 7, Hour = 9, Minute = 0 },
		-- A UTC Unix time that replaces the schedule (for a skipped or moved week); 0 = off.
		NextUpdateOverride = 0,
		-- The automatic weekly Giant Feast: Saturday 8:30-9:00 AM Pacific on every server.
		FeastStart = { Weekday = 7, Hour = 8, Minute = 30 },
		FeastWindowMinutes = 30,
		-- The admin-started Feast.
		FeastSeconds = 300,
		FeastMassMultiplier = 2,
		AdminFeastCooldownSeconds = 60,
		-- TODO(owner): replace 0 with your Roblox UserId (the number in your profile URL).
		-- Only these UserIds see the Start Feast button, and the server checks it again.
		AdminUserIds = { 0 },
		FeastTopic = "GiantFeast",
		MessagingRetryAttempts = 3,
		MessagingRetrySeconds = 5,
		-- New players finish the tutorial first; set true to test the card in Studio.
		ShowWhatsNewToNewPlayers = false,
		WhatsNew = {
			"A countdown sign in the plaza shows when the next update lands.",
			"Every Saturday at 8:30 AM Pacific: the Giant Feast! Blobs grow 2x.",
			"Check back each Saturday for new foods, blobs and events.",
		},
	},
}

for _, food in Config.Foods do
	table.freeze(food)
end
table.freeze(Config.Foods)
table.freeze(Config.SnackSpecials)
table.freeze(Config.ArmCooldowns)
table.freeze(Config.ArmCosts)
table.freeze(Config.BlobTiers)
table.freeze(Config.DailyRewards)
table.freeze(Config.LiveOps.ReleasedOn)
table.freeze(Config.LiveOps.UpdateTime)
table.freeze(Config.LiveOps.FeastStart)
table.freeze(Config.LiveOps.AdminUserIds)
table.freeze(Config.LiveOps.WhatsNew)
table.freeze(Config.LiveOps)

return table.freeze(Config)
