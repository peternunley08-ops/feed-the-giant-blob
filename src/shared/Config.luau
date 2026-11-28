--!strict
-- Every tunable number lives here. Change values here, not in game code.

local Config = {
	-- Client-only blob animation (src/client/BlobLife.luau). Purely visual.
	BlobLife = table.freeze({
		ViewDistance = 230, -- studs; farther blobs stay still
		ScanInterval = 0.5, -- seconds between looks for new blobs
		FlightDuration = 0.38, -- seconds a thrown food is in the air
		-- Idle
		BreathFrequency = 2.8, -- radians per second
		BreathHeight = 0.047, -- fraction of height
		WobbleFrequency = 1.8,
		WobbleAngle = 0.022, -- radians
		BlinkInterval = NumberRange.new(2.2, 5.6), -- seconds between blinks
		BlinkDuration = 0.18,
		BlinkDepth = 0.94, -- how shut the eyes get (1 = fully)
		PupilDrift = 0.12, -- studs at template size
		PupilDriftFrequency = 0.9,
		PupilFadeHeight = 0.35, -- pupils fade when eyes are this squashed
		IdleMouthHeight = 0.72,
		-- Anticipation
		PupilTrack = 0.29,
		GazeSoftness = 0.7,
		AnticipateEyes = 0.15, -- eyes widen as food nears
		OpenWidth = 0.24,
		OpenHeight = 0.43,
		-- Chomp
		Smile = Vector3.new(1.25, 0.45, 1),
		ClosedBite = Vector3.new(1.12, 0.13, 1),
		SatisfiedEyes = 0.44, -- happy squint height
		SatisfiedDuration = 0.5,
		BiteCloseDuration = 0.12, -- seconds the mouth snaps shut on each chomp
		ReopenDuration = 0.1, -- seconds to reopen after a chomp when more food flies in
		BiteDuration = 0.48,
		BiteCycles = 1.5,
		BiteSquash = 0.24,
		BiteWobble = 0.12,
		CrumbCount = 10,
		CrumbLifetime = NumberRange.new(0.22, 0.42),
		CrumbSpeed = NumberRange.new(5, 12),
		CrumbSize = 0.28,
		CrumbSpread = 47, -- degrees
		ParticleLight = 0.65,
		-- Growth spring
		GrowthDecay = 7,
		GrowthFrequency = 13,
		MinGrowthRatio = 0.05,
		-- Fullness (share of PopMass where the excitement starts)
		FullnessStarts = 0.77,
		FullEyes = 0.27,
		FullMouthWidth = 0.28,
		FullMouthHeight = 0.53,
		TremorFrequency = 38,
		TremorJitterFrequency = 31,
		TremorAngle = 0.045,
		GlowPulseFrequency = 7,
		GlowFill = 0.3,
		GlowColor = Color3.fromRGB(255, 235, 161),
		-- Tier-up
		TierDuration = 0.78,
		TierStretch = 0.18,
		TierLift = 1.65,
		SweepColor = Color3.fromRGB(255, 248, 207),
		SweepFlash = 0.85,
		BellyDelay = 0.35, -- share of TierDuration before the belly flashes
		RingSegments = 24,
		RingStart = 2,
		RingTravel = 8,
		RingHeight = 0.35,
		RingCoverage = 0.86,
		RingThickness = 0.18,
		SparkleCount = 32,
		SparkleLifetime = NumberRange.new(0.4, 0.8),
		SparkleSpeed = NumberRange.new(12, 24),
		SparkleSize = 0.48,
		SparkleSpread = 180,
	}),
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

	-- Invites (M8): when the Invite button shows, and the one-time referral reward.
	Invites = {
		CooldownSeconds = 300, -- the Invite button shows at most once per 5 minutes
		ShowSeconds = 15, -- it hides by itself after this long
		-- Saved for later milestones, which turn these ids into real items.
		ReferralRewardIds = { "BuddyBurger", "BuddyCap" },
	},

	-- LiveOps (M10). Every weekly publish: bump Version, set LiveOps.ReleasedOn to the
	-- Pacific date of the publish, and rewrite LiveOps.WhatsNew.
	Version = "0.10.0",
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
table.freeze(Config.PopMassByTier)
table.freeze(Config.MaxScaleByTier)
table.freeze(Config.PopPayoutByTier)
table.freeze(Config.DailyRewards)
table.freeze(Config.Invites.ReferralRewardIds)
table.freeze(Config.Invites)
table.freeze(Config.LiveOps.ReleasedOn)
table.freeze(Config.LiveOps.UpdateTime)
table.freeze(Config.LiveOps.FeastStart)
table.freeze(Config.LiveOps.AdminUserIds)
table.freeze(Config.LiveOps.WhatsNew)
table.freeze(Config.LiveOps)
table.freeze(Config.Shouts.Messages)
table.freeze(Config.Shouts)

return table.freeze(Config)
