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

-- Expires: unix seconds (os.time()) when the code stops working; leave nil for no end date.
export type CodeReward = { Coins: number?, WardrobeItem: string?, Expires: number? }

local Config = {
	Codes = table.freeze({
		BLOBMAS = table.freeze({ Coins = 500 } :: CodeReward),
	} :: { [string]: CodeReward }),
	RedeemCodeRateLimit = 1,
	RedeemCodeMaxLength = 64,
	RedeemCodeToastSeconds = 3,
	StoreResultSeconds = 4, -- how long the Store's thank-you / "nothing was charged" card stays up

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
		GulpDuration = 0.7,
		GulpBulge = 0.28,
		GulpDecay = 2.5,
		GulpCycles = 1.25,
		GulpRippleDelay = 0.13, -- fraction of the swell before it reaches the next feature
		GulpBlendDuration = 0.08, -- blend from the displayed pose on a rapid repeat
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
		RingSegments = 40,
		RingStart = 2,
		RingTravel = 8,
		RingHeight = 0.35,
		RingCoverage = 1.02,
		RingThickness = 0.18,
		SparkleCount = 32,
		SparkleLifetime = NumberRange.new(0.4, 0.8),
		SparkleSpeed = NumberRange.new(12, 24),
		SparkleSize = 0.48,
		SparkleSpread = 180,
	}),
	-- Client-only sound (src/client/SoundFx.luau). Every ID is Roblox licensed partner
	-- audio from docs/research/2026-11-28-sound-ids.md (ProSoundEffects / APMOfficial).
	-- Id: asset id. Volume: 0-10. PlaybackSpeed: base pitch. Jitter: random pitch +/- share.
	-- MaxConcurrent: pool size, so rapid events never stack. MinInterval: seconds between plays.
	-- World: 3D at the blob, else 2D. StopAfter: fade out after this many seconds.
	Sounds = {
		-- Alternatives: 9126229255 Whoosh By Fast Airy, 9119900791 Synth Whoosh Cartoonish 1,
		-- 9119198140 Slide Whistle 4 (silly arc).
		Throw = {
			Id = 9119740811, -- Swoosh Pack High End 22 (0.7 s, short enough for rapid throws)
			Volume = 0.45,
			PlaybackSpeed = 1.1,
			Jitter = 0.12,
			MaxConcurrent = 3,
			Group = "SFX",
		},
		-- Alternatives: 9119216679 Sloppy Eating 9, 9113861674 Comic Slurp 6 (cuter),
		-- 9114171855 Drinking Gulping 2, 9114624133 Goblin Gobble 1.
		Chomp = {
			Id = 9114574294, -- Giant Bug Chomps 3, sped up so it sounds cute, not gross
			Volume = 0.7,
			PlaybackSpeed = 1.3,
			Jitter = 0.1,
			MaxConcurrent = 4,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 9113854528 Comic Boinks 6, 9113864076 Comic Tube Doink 1,
		-- 9112752910 Bubble Wobble Comic Bloops 4.
		Boing = {
			Id = 9113854411, -- Comic Boinks 2 (the squish on the chomp jiggle)
			Volume = 0.4,
			PlaybackSpeed = 1,
			Jitter = 0.15,
			MaxConcurrent = 2,
			MinInterval = 0.2,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 9126076030 Synth Sparkle Tone Burst Pin, 9116163687 Key Dings 11.
		CoinDing = {
			Id = 9126073001, -- Synth Sparkle Tone High Pitch Bell Tone Ding
			Volume = 0.3,
			PlaybackSpeed = 1,
			Jitter = 0.08,
			MaxConcurrent = 2,
			MinInterval = 0.12,
			Group = "SFX",
		},
		-- Wish lantern release (issue #216): the same sparkle ding as CoinDing, slower and softer.
		WishRelease = {
			Id = 9126073001,
			Volume = 0.35,
			PlaybackSpeed = 0.75,
			Jitter = 0.05,
			MaxConcurrent = 2,
			MinInterval = 0.5,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 9113849651 Coin Throws 3, 9113849583 Coin Throws 2.
		CoinShower = {
			Id = 9113849445, -- Coins Or Keys Jingle 5
			Volume = 0.8,
			PlaybackSpeed = 1,
			Jitter = 0.05,
			MaxConcurrent = 2,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 9119816710 Synth Power Up Wind Ups Rise 2, 9125805781 Rising Whoosh,
		-- 9113436640 Big Suck Deep Groaning Build Up (growing rumble).
		Riser = {
			Id = 9117297453, -- Phasey Synth Power Up High Pitched Rise 2 (looped)
			Volume = 0.35,
			PlaybackSpeed = 0.8, -- pitch at the start of the riser; see SoundMix.RiserTopSpeed
			MaxConcurrent = 1,
			Group = "SFX",
			World = true,
		},
		PopBalloon = {
			Id = 9113263647, -- Balloon Pop 4
			Volume = 0.95, -- layered with Splat, Cheer and CoinShower, so keep it under 1
			PlaybackSpeed = 0.9,
			Jitter = 0.05,
			MaxConcurrent = 2,
			Group = "SFX",
			World = true,
		},
		-- Alternative: 9113663566 Cake Wet Splats 4.
		PopSplat = {
			Id = 9120628323, -- Web Shoot Big Juicy Splat Impact 7
			Volume = 0.9,
			PlaybackSpeed = 1,
			Jitter = 0.05,
			MaxConcurrent = 2,
			Group = "SFX",
			World = true,
		},
		PopCheer = {
			Id = 9112766176, -- Crowd Cheer And Applause 1 (41 s, so it fades after ~3 s)
			Volume = 0.55,
			PlaybackSpeed = 1,
			MaxConcurrent = 2,
			StopAfter = 3,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 1837762472 Victory Dance (sting a), 9040172806 Small Discoveries (sting b).
		TierFanfare = {
			Id = 9114898840, -- Kazoo Fanfare 9
			Volume = 0.8,
			PlaybackSpeed = 1,
			MaxConcurrent = 1,
			Group = "SFX",
			World = true,
		},
		-- Alternative: 9116394545 Magic Glows Soft Clusters Of Chiming Hits 1.
		TierSparkle = {
			Id = 9116395089, -- Magic Glows Soft Clusters Of Chiming Hits 4
			Volume = 0.6,
			PlaybackSpeed = 1,
			MaxConcurrent = 1,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 9119717523 Switch Click Toggle 2, 9113649171 Button Click And Ring 1.
		Click = {
			Id = 9119717529, -- Switch Click On Or Off Toggle Button 1
			Volume = 0.5,
			PlaybackSpeed = 1,
			Jitter = 0.06,
			MaxConcurrent = 2,
			MinInterval = 0.05,
			Group = "UI",
		},
		-- Alternatives: 9113728756 Cash Register 5, 9117887138 Power Up Sweeteners 3.
		Upgrade = {
			Id = 9113728049, -- Cash Register 2
			Volume = 0.6,
			PlaybackSpeed = 1,
			MaxConcurrent = 1,
			Group = "UI",
		},
		-- Snack Stand buy (src/client/SnackStandUI.luau): the Upgrade register, a little higher
		-- so it reads as a small snack, not a big upgrade. SFXMint swap: office-cash-register-05
		-- (docs/research/2026-12-09-sfxmint-picks.md).
		SnackBuy = {
			Id = 9113728049, -- Cash Register 2
			Volume = 0.5,
			PlaybackSpeed = 1.2,
			Jitter = 0.05,
			MaxConcurrent = 1,
			MinInterval = 0.2,
			Group = "UI",
		},
		-- Alternatives: 1837715911 Bouncy Block (sting), 9119447936 Sparkle Bell Wind Chimes 1.
		Daily = {
			Id = 9040172794, -- Small Discoveries (sting a)
			Volume = 0.7,
			PlaybackSpeed = 1,
			MaxConcurrent = 1,
			Group = "UI",
		},
		TreeLit = {
			Id = 9119447936, -- Sparkle Bell Wind Chimes 1
			Volume = 0.65,
			PlaybackSpeed = 1.05,
			MaxConcurrent = 1,
			Group = "SFX",
			World = true,
		},
		-- Alternatives: 9113864448 Comic Tube Doink 6, 9114381603 Fat Beeps Deep Bubble 1,
		-- 9125745977 Plastic Bump Bonking, 9113085764 Alarm Buzzer 5 (harsher).
		NoCoins = {
			Id = 9113496956, -- Body Hit Comic 1 (a soft bonk)
			Volume = 0.5,
			PlaybackSpeed = 1.1,
			Jitter = 0.05,
			MaxConcurrent = 1,
			MinInterval = 0.25,
			Group = "UI",
		},
		-- Blob-dex NEW toast (SX-017): the tier sparkle, a little higher and quicker.
		DexNew = {
			Id = 9116395089,
			Volume = 0.5,
			PlaybackSpeed = 1.25,
			MaxConcurrent = 1,
			MinInterval = 1,
			Group = "UI",
		},
		-- Baby eggs (SX-080..083): existing sounds pitched up so they read as small and cute.
		EggTick = {
			Id = 9113854411, -- Boing, high and quiet: a ready egg wiggling
			Volume = 0.2,
			PlaybackSpeed = 1.7,
			Jitter = 0.08,
			MaxConcurrent = 1,
			MinInterval = 2.5,
			Group = "SFX",
			World = true,
		},
		EggCrack = {
			Id = 9113263647, -- Balloon Pop, high: the shell cracking
			Volume = 0.5,
			PlaybackSpeed = 1.6,
			Jitter = 0.05,
			MaxConcurrent = 1,
			MinInterval = 0.5,
			Group = "SFX",
		},
		BabySqueak = {
			Id = 9113854411, -- Boing, very high: the baby's first squeak
			Volume = 0.45,
			PlaybackSpeed = 2.1,
			Jitter = 0.06,
			MaxConcurrent = 1,
			MinInterval = 0.5,
			Group = "SFX",
		},
		BabyHop = {
			Id = 9113854411, -- Boing, high: a baby hopping out next to the blob
			Volume = 0.35,
			PlaybackSpeed = 1.5,
			Jitter = 0.1,
			MaxConcurrent = 2,
			MinInterval = 0.3,
			Group = "SFX",
			World = true,
		},
	},
	SoundMix = table.freeze({
		RollOffMin = 25, -- studs at full volume (about one plot)
		RollOffMax = 140, -- studs where a world sound goes silent
		OtherBlobVolume = 0.45, -- world sounds from other players' blobs
		RiserStarts = 0.75, -- share of PopMass where the riser fades in
		RiserTopSpeed = 1.35, -- riser pitch when the blob is full
		RiserFade = 3, -- how fast the riser volume follows (per second)
		TierDelay = 0.45, -- seconds after the POP before the tier fanfare
		FadeSeconds = 0.6, -- fade for sounds with StopAfter
		SfxVolume = 1,
		UiVolume = 0.8,
	}),
	Music = table.freeze({
		-- All APMOfficial. Played in order from a random start, crossfading between tracks.
		Tracks = table.freeze({
			table.freeze({ Id = 9047837288, Name = "Playful Promenade" }),
			table.freeze({ Id = 9045344810, Name = "Bouncy Vision" }),
			table.freeze({ Id = 1842414898, Name = "Happy-Go-Lively" }),
			table.freeze({ Id = 1841647421, Name = "Cartoon Capers" }),
			table.freeze({ Id = 9047876673, Name = "Happy Adventure" }),
		}),
		Volume = 0.12, -- owner: music got annoying at 0.25 (Dec 2 notes)
		CrossfadeSeconds = 4,
		DuckVolume = 0.35, -- share of music volume left during the POP
		DuckSeconds = 2.5,
		DuckFade = 6, -- how fast the duck moves (per second)
	}),
	-- Settings panel (issue #275). The music default is Music.Volume above.
	Settings = table.freeze({
		SfxDefault = 1,
		Step = 0.1, -- the - and + buttons on each slider
		SendDelay = 0.6, -- seconds of no changes before the client saves
		MaxPerSecond = 2, -- server rate limit for SaveSettings
	}),
	-- Candy HUD look (client/UiStyle.luau).
	Ui = table.freeze({
		StrokePx = 3,
		LipShare = 0.12, -- bottom share of a candy button painted as the slab's darker edge
		LipPressedShare = 0.03, -- what is left of that edge while the button is held down
		LipShade = 0.5, -- how far the edge is mixed toward ink
		HeaderBands = 5, -- diagonal bands on a menu title; NumberSequence allows 20 stops, so 5 max
		HeaderBandFade = 0.86,
		PressScale = 0.92,
		PressSeconds = 0.12,
		HeaderPx = 52, -- menu title strip; tall enough to hold the round close button
		CloseButtonPx = 44, -- smallest comfortable thumb target
		CardRadius = 18,
		CardPadPx = 8,
		-- Left-edge menu dock (UiStyle.DockMenu): 4 primary tiles + a "More" popover (5 dock slots
		-- total). Landscape phones wrap into a 2-row grid above the thumbstick.
		DockEdgePx = 10,
		DockTouchPx = 44, -- >= 44 px phone thumb target
		DockTilePx = 56, -- everyday tile size on PC
		DockGapPx = 6,
		DockTopPx = 8,
		DockPcChatClearPx = 224, -- bottom-left reserve so PC dock clears bottom-left chat
		PcChatHeightScale = 0.55, -- compact bottom-left PC TextChatService window
		DockLandscapeWidthPx = 540,
		DockCompactHeightPx = 500,
		-- Right-edge HUD. Short landscape screens put utilities just inside the progress rail.
		HudScaleMax = 2.25, -- PC HUD grows with the window up to this (UiStyle.HudScale)
		HudBaseWidthPx = 960, -- PC scale is 1 at this window size and 2 at 1920x1080
		HudBaseHeightPx = 540,
		PanelFitShare = 0.92, -- a scaled-up menu panel never covers more of the window than this
		HudScaleTopbarMin = 1.15, -- above this the status pills move below Roblox's 44 px topbar
		HudPillWidthPx = 124,
		HudCoinHeightPx = 44,
		HudProgressWidthPx = 190,
		HudTrackerHeightPx = 44,
		HudWorldHeightPx = 44,
		HudTopPx = 6,
		HudGapPx = 6,
		TopbarMinHeightPx = 36,
		TopbarCoinWidthPx = 108,
		TopbarPopWidthPx = 116,
		TopbarTrackerWidthPx = 136,
		TopbarWorldWidthPx = 122,
		TopbarFeedbackWidthPx = 44,
		FeedbackErrorSeconds = 3,
		HudProgressScale = 0.2,
		HudPortraitProgressScale = 0.28,
		HudPortraitBannerSpacePx = 72,
		HudBannerMaxWidthPx = 420,
		RightStackWidthPx = 196,
		RightStackCompactWidthPx = 168,
		RightStackEdgePx = 10,
		RightStackGapPx = 6,
		RightStackCompactGapPx = 4,
		RightStackShortPx = 550,
		BoostsPillWidthPx = 188,
		FriendChipWidthPx = 168,
		FriendChipHeightPx = 24,
		FriendChipCompactHeightPx = 20,
		InviteToastWidthPx = 196,
		InviteToastHeightPx = 86,
		InviteToastCompactHeightPx = 76,
		DropOddsToggleWidthPx = 112,
		DropOddsToggleHeightPx = 44,
		DropOddsPanelWidthPx = 250,
		DropOddsPanelHeightPx = 132,
		DropOddsGapPx = 8,
		MoreCols = 3,
		MoreCellWidthPx = 72,
		MoreCellHeightPx = 56,
		MoreMaxHeightPx = 256,
		TutorialArrowPx = 44, -- tutorial pointer beside the Upgrades tile
		-- More = true folds the toggle into the "More" popover; Attention = true badges "More" when visible.
		Dock = table.freeze({
			Upgrades = table.freeze({ Order = 1, Icon = "⬆" }),
			Babies = table.freeze({ Order = 2, Icon = "🥚" }),
			Wardrobe = table.freeze({ Order = 3, Icon = "🎩" }),
			Store = table.freeze({ Order = 4, Icon = "🛒", More = false }),
			DailyButton = table.freeze({ Order = 1, Icon = "🎁", More = true, Attention = true }),
			BigBang = table.freeze({ Order = 2, Icon = "💥", More = true, Attention = true }),
			Tasks = table.freeze({ Order = 3, Icon = "📋", More = true }),
			BlobPass = table.freeze({ Order = 4, Icon = "⭐", More = true }),
			Guide = table.freeze({ Order = 5, Icon = "🗺", More = true }),
			Worlds = table.freeze({ Order = 6, Icon = "🌍", More = true }),
			Shapes = table.freeze({ Order = 7, Icon = "✨", More = true }),
			["Blob-dex"] = table.freeze({ Order = 8, Icon = "📖", More = true }),
			Shouts = table.freeze({ Order = 9, Icon = "💬", More = true }),
			Codes = table.freeze({ Order = 10, Icon = "🎟", More = true }),
			Feedback = table.freeze({ Order = 15, Icon = "✎", More = true }),
			Biggest = table.freeze({ Order = 11, Icon = "👑", More = true }),
			Settings = table.freeze({ Order = 12, Icon = "⚙", More = true }),
			AdminFeast = table.freeze({ Order = 13, Icon = "🍗", More = true }),
			AdminGloop = table.freeze({ Order = 14, Icon = "👾", More = true }),
		}),
		BannerTopPx = 8, -- goal and event banners have their own top-center lane
		TouchPanelTopPx = 48,
		TouchPanelBottomPx = 12,
		TouchEventWidthPx = 280,
		TouchEventChipPx = 26,
		-- Menu panels pop in and shrink out (StoreUI); reduced motion keeps only the click.
		PanelStartScale = 0.92,
		PanelPopSeconds = 0.18,
		PanelCloseSeconds = 0.12,
		PanelCloseSpeed = 0.9, -- close click plays a little lower than the open click
		-- "Need N more" on an Upgrades button you can't afford yet.
		NeedMoreSeconds = 1.5,
		UnlockHintSeconds = 3.5, -- Wardrobe "how to unlock" hints are longer than "Need N more"
		ShakeOffsetsPx = table.freeze({ -6, 6, -4, 4, -2, 0 }),
		ShakeStepSeconds = 0.035,
	}),
	Dopamine = table.freeze({
		Enabled = true,
		HitStop = 0.09,
		HushVolume = 0.08,
		FovKick = 8,
		FovLimit = 120,
		FovIn = 0.08,
		FovOut = 0.24,
		FlashBrightness = 0.12,
		FlashSeconds = 0.16,
		FlashInterval = 0.4,
		ComboSteps = table.freeze({ 0, 2, 4, 7, 9 }),
		ComboTiers = table.freeze({
			{ Hits = 10, Color = Color3.fromRGB(255, 212, 59) },
			{ Hits = 25, Color = Color3.fromRGB(255, 146, 110) },
			{ Hits = 50, Color = Color3.fromRGB(255, 109, 190) },
		}),
		LabelColor = Color3.fromRGB(255, 255, 231),
		LabelPool = 8,
		LabelSize = Vector2.new(120, 38),
		LabelSeconds = 0.65,
		LabelOffset = Vector3.new(0, 2, 0),
		LabelDrift = 3,
		LabelArc = 3,
		CoinBounceSeconds = 0.5,
		CoinBounce = 0.4,
		CoinLaunch = 0.42,
		CoinGravityScale = 2,
		CoinStagger = 0.4,
		CoinFlight = 0.46,
		CoinArc = 8,
		DingInterval = 0.13,
		CashReplicationGrace = 0.08,
		CashRollSeconds = 0.48,
		CashPulse = 0.22,
		PressureStarts = 0.85,
		PressureGlowHz = NumberRange.new(1.5, 2.2),
		StripeTilt = 25,
		StripeTravel = 0.14,
		StripeSeconds = 0.48,
		StripeOpacity = NumberRange.new(0.72, 0.92),
		StripeColors = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(180, 64, 126)),
			ColorSequenceKeypoint.new(0.18, Color3.fromRGB(180, 64, 126)),
			ColorSequenceKeypoint.new(0.22, Color3.fromRGB(219, 88, 145)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(219, 88, 145)),
			ColorSequenceKeypoint.new(0.46, Color3.fromRGB(180, 64, 126)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(180, 64, 126)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(219, 88, 145)),
			ColorSequenceKeypoint.new(0.9, Color3.fromRGB(219, 88, 145)),
			ColorSequenceKeypoint.new(0.94, Color3.fromRGB(180, 64, 126)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 64, 126)),
		}),
		SweatColor = Color3.fromRGB(131, 220, 255),
		SweatRate = NumberRange.new(4, 12),
		SweatSize = NumberSequence.new(0.48, 0.22),
		SweatLifetime = NumberRange.new(0.32, 0.48),
		SweatSpeed = NumberRange.new(9, 14),
		SweatSpread = Vector2.new(46, 46),
		SweatGravity = 38,
		SweatStretch = -0.45,
		CritChance = 0.10,
		CritGrowth = 2,
		CritPitch = 1.35,
		CritStars = 10,
		CritColor = Color3.fromRGB(255, 212, 59),
		CritSpeed = NumberRange.new(8, 16),
		CritLife = NumberRange.new(0.32, 0.52),
		CritSize = NumberSequence.new(0.8, 0),
		CritSpread = Vector2.new(180, 180),
		CritLabelLift = 3,
	}),

	-- Closest the normal camera may come, in studs. Stops a throw-click from sliding into your head.
	CameraMinZoom = 12,
	-- Owner-only trailer tools (src/client/Trailer.client.luau): F8 clean capture, F7 camera.
	Trailer = table.freeze({
		OwnerUserId = 12075430691,
		PlazaCenter = Vector3.zero,
		Smoothing = 5,
		MaxDeltaTime = 1 / 15,
		PopFovBoost = 10,
		PopPulseSeconds = 0.45,
		Shots = table.freeze({
			[Enum.KeyCode.KeypadOne] = table.freeze({
				Position = Vector3.new(0, 60, 115),
				LookAt = Vector3.new(0, 8, 0),
				Fov = 55,
			}),
			[Enum.KeyCode.KeypadTwo] = table.freeze({
				Position = Vector3.new(35, 13, 42),
				LookAt = Vector3.new(0, 8, 0),
				Fov = 45,
			}),
			[Enum.KeyCode.KeypadThree] = table.freeze({
				Position = Vector3.new(-75, 35, -55),
				LookAt = Vector3.new(0, 10, 0),
				Fov = 60,
			}),
		}),
	}),

	-- Mega POP (src/client/MegaPop.luau + MegaPopPieces.luau, math in shared/MegaPopMath.luau).
	-- Client-only and purely cosmetic: the server already paid the coins before any of this runs.
	-- "Size scale" is the popped blob's height / SizeUnit, clamped to 1..MaxSizeScale.
	PopCamera = table.freeze({
		MinTier = 4,
		Seconds = 1.5,
		Degrees = 70,
		MinRadius = 24,
		Clearance = 2,
	}),
	MegaPop = table.freeze({
		-- Wind-up: the blob swells, shakes and flashes white before it bursts.
		WindUpSeconds = 0.35,
		WindUpInflate = 0.15, -- share the blob grows during the wind-up
		WindUpTremor = 4, -- tremble strength (BlobLife fullness is 1 when full)
		WindUpFlash = 0.85, -- how white the body gets at the very end (0-1)
		FlashColor = Color3.fromRGB(255, 255, 255),
		-- Size and tier scaling
		SizeUnit = 6, -- studs of blob height for size scale 1
		MaxSizeScale = 4,
		TierBoost = 0.12, -- extra effect per tier above 1 (Rainbow = +60%)
		-- Piece counts at size scale 1, tier 1, for your own POP. Counts grow with
		-- sqrt(size scale) x tier boost; piece size grows with size scale.
		Confetti = 50,
		Coins = 24,
		Goo = 12,
		RingSegments = 18, -- shockwave ring pieces (fixed, not scaled)
		OtherRingSegments = 10,
		-- Budgets. One POP never makes more than its cap, and every POP on screen together
		-- never makes more than MaxLivePieces (8 players: 1 x 150 + 7 x 30 = 360).
		MaxPartsPerPop = 150,
		OtherShare = 0.2, -- other players' POPs get this share of the counts and the cap
		MaxLivePieces = 360,
		FarDistance = 260, -- studs from the camera; farther POPs skip the burst
		-- Motion (studs, studs/s, seconds)
		ConfettiSpeed = NumberRange.new(26, 52),
		ConfettiSpread = 26,
		ConfettiGravity = 55,
		ConfettiDrag = 1.6,
		ConfettiLife = NumberRange.new(1.4, 2.2),
		ConfettiSize = Vector3.new(0.7, 0.12, 1.1),
		CoinSpeed = NumberRange.new(38, 64),
		CoinSpread = 18,
		CoinGravity = 95,
		CoinLife = NumberRange.new(1.1, 1.6),
		CoinSize = Vector3.new(0.22, 1.4, 1.4),
		CoinColor = Color3.fromRGB(255, 211, 65),
		GooSpeed = NumberRange.new(14, 30),
		GooSpread = 34,
		GooGravity = 100,
		GooBounce = 0.45, -- share of speed kept per bounce
		GooLife = NumberRange.new(1.5, 2.1),
		GooSize = NumberRange.new(0.9, 1.8),
		FadeShare = 0.3, -- last share of each piece's life spent fading out
		FlashSeconds = 0.28,
		RingSeconds = 0.65,
		RingRadius = 2.2, -- final ring radius in blob heights
		RingThickness = 0.5,
		RingColor = Color3.fromRGB(255, 248, 214),
		-- Camera shake (translation only, so it never fights the camera or POP Cam)
		ShakeEnabled = true, -- accessibility switch; reduced motion also turns it off
		ShakeSeconds = 0.45,
		ShakeFrequency = 26,
		MineShake = 1.1, -- studs for your own POP at size scale 1
		NearShake = 0.35, -- studs for another POP right next to you
		NearDistance = 90, -- other POPs farther than this do not shake
		MaxShake = 2,
		PopCamShake = 0.5, -- share of the shake while POP Cam is swinging
		-- Payoff text
		TextSeconds = 1.8,
		TextRise = 9, -- studs the text flies up
		TextSize = Vector2.new(460, 150), -- pixels for your POP; others use OtherTextScale
		OtherTextScale = 0.55,
		TextColor = Color3.fromRGB(255, 211, 65),
		TierTextColor = Color3.fromRGB(255, 255, 255),
		-- Sound
		MineVolume = 1.5, -- POP layers on your own POP
		BoomSpeed = 0.62, -- a low, slowed copy of the balloon pop under your POP
		BoomVolume = 0.9,
		RiserPeakVolume = 1.6, -- riser loudness at the top of the wind-up (x its Volume)
		RiserPeakSpeed = 1.55,
		RiserPeakFade = 18,
		DuckVolume = 0.2, -- music share left during your POP (Music.DuckVolume is the default)
		DuckSeconds = 3,
		-- Confetti colors per tier (Config.BlobTiers order)
		TierPalettes = table.freeze({
			table.freeze({
				Color3.fromRGB(120, 220, 90),
				Color3.fromRGB(200, 245, 110),
				Color3.fromRGB(255, 236, 120),
			}),
			table.freeze({
				Color3.fromRGB(80, 159, 255),
				Color3.fromRGB(130, 220, 255),
				Color3.fromRGB(240, 250, 255),
			}),
			table.freeze({
				Color3.fromRGB(255, 120, 193),
				Color3.fromRGB(255, 190, 225),
				Color3.fromRGB(255, 240, 150),
			}),
			table.freeze({
				Color3.fromRGB(255, 204, 62),
				Color3.fromRGB(255, 240, 160),
				Color3.fromRGB(255, 160, 40),
			}),
			table.freeze({
				Color3.fromRGB(113, 70, 203),
				Color3.fromRGB(60, 40, 140),
				Color3.fromRGB(190, 160, 255),
				Color3.fromRGB(255, 255, 255),
			}),
			table.freeze({
				Color3.fromRGB(255, 90, 90),
				Color3.fromRGB(255, 180, 60),
				Color3.fromRGB(255, 240, 90),
				Color3.fromRGB(90, 220, 120),
				Color3.fromRGB(80, 170, 255),
				Color3.fromRGB(190, 110, 255),
			}),
		}),
		-- Mutation POPs: text color and label (same colors as the MutationFx banners)
		Mutations = table.freeze({
			Sparkly = table.freeze({ Color = Color3.fromRGB(245, 184, 36), Label = "SPARKLY POP!" }),
			Jelly = table.freeze({ Color = Color3.fromRGB(78, 205, 196), Label = "JELLY POP!" }),
			Frosty = table.freeze({ Color = Color3.fromRGB(92, 188, 255), Label = "FROSTY POP!" }),
			Bubbly = table.freeze({ Color = Color3.fromRGB(238, 122, 206), Label = "BUBBLY POP!" }),
			Starry = table.freeze({ Color = Color3.fromRGB(150, 120, 255), Label = "STARRY POP!!" }),
		}),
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
	PopPayoutByTier = { 160, 240, 1200, 4800, 16000, 60000 },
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

	-- Blob-dex 2.0 (M12): free discoveries and completion rewards.
	DexCellRewardSeconds = 120,
	DexCellRewardPopShare = 0.5, -- cap relative to the completed tier's base POP
	DexRowRewards = table.freeze({
		None = "ClassicCap",
		Sparkly = "GlitterBow",
		Jelly = "JellyCrown",
		Frosty = "SnowflakeBeanie",
		Bubbly = "BubbleHalo",
		Starry = "StarryTiara",
	} :: { [string]: string }),
	DexColRewards = table.freeze({
		Green = "CloverPatch",
		Blue = "SplashFountain",
		Pink = "CandyArch",
		Gold = "GoldTrophy",
		Galaxy = "StarLantern",
		Rainbow = "RainbowGate",
	} :: { [string]: string }),
	TierCoinBonus = 0.5,
	PopSplashShare = 0.05,
	PopSplashRadius = 80,

	-- Blob Babies (M19): eggs and hatching are free. Species looks live in BabySpecies (#361).
	-- Never rename a species or move it to another rarity: saves store the name.
	EggEveryPops = 5,
	EggHatchSeconds = 600,
	MaxPendingEggs = 6,
	BabyPower = table.freeze({
		Rarity = table.freeze({
			Common = 4,
			Uncommon = 7,
			Rare = 12,
			Epic = 20,
			Legendary = 32,
			Mythic = 44,
		}),
		DeliveriesPerLevel = 3,
		MaxLevel = 10,
		PowerPerLevel = 2,
		GoldenCopies = 5,
		GoldenMultiplier = 2,
	}),
	BabySlots = 3,
	BabyMaxFollowers = 4, -- slots never go past this, to keep phones smooth
	BabyDexRowsForSlot = 3, -- filled Blob-dex rows that unlock one extra slot (#361)
	-- Baby clothes (#361): looks only. Rarer babies get more slots (BabyDress checks them).
	-- Hats are the Wardrobe hats the player owns. Name tags use NamePrefixes/NameSuffixes only.
	-- shortcut: faces and backs are free for everyone; make some earned when rewards need them.
	BabyDress = table.freeze({
		Slots = table.freeze({
			Common = { "Hat" },
			Uncommon = { "Hat", "Tint" },
			Rare = { "Hat", "Face", "Tint", "Sparkle" },
			Epic = { "Hat", "Face", "Back", "Tint", "Sparkle", "Leash" },
			Legendary = {
				"Hat",
				"Face",
				"Back",
				"Tint",
				"Sparkle",
				"Leash",
				"NamePrefix",
				"NameSuffix",
			},
			Mythic = { "Hat", "Face", "Back", "Tint", "NamePrefix", "NameSuffix" }, -- own aura and leash
		}),
		Tints = {
			{ Name = "Peach", Color = Color3.fromRGB(255, 196, 160) },
			{ Name = "Mint", Color = Color3.fromRGB(170, 240, 200) },
			{ Name = "Lilac", Color = Color3.fromRGB(205, 180, 255) },
		},
		Faces = {
			{ Id = "RoundGlasses", Name = "Round Glasses" },
			{ Id = "TinyBow", Name = "Tiny Bow" },
		},
		Backs = {
			{ Id = "PuffWings", Name = "Puff Wings" },
			{ Id = "HeroCape", Name = "Hero Cape" },
			{ Id = "SnackPack", Name = "Snack Pack" },
		},
		LeashColors = {
			{ Name = "Bubblegum", Color = Color3.fromRGB(255, 140, 200) },
			{ Name = "Ocean", Color = Color3.fromRGB(90, 170, 255) },
			{ Name = "Lime", Color = Color3.fromRGB(170, 240, 90) },
			{ Name = "Sunny", Color = Color3.fromRGB(255, 215, 90) },
		},
	}),
	-- Mythic goals (#361): free, never random, never sold. Reaching Need on Stat grants the baby
	-- once. Stats are counted by MythicGoals.Stats.
	MythicGoals = table.freeze({
		table.freeze({ BabyId = "Bitty Bang", Stat = "BigBangs", Need = 3 }),
		table.freeze({ BabyId = "Greatling", Stat = "GloopHelps", Need = 10 }),
		table.freeze({ BabyId = "Gloopstar Jr", Stat = "HubAreas", Need = 4 }),
		table.freeze({ BabyId = "Everbloom", Stat = "Species", Need = 50 }),
	}),
	BabyRarities = table.freeze({
		table.freeze({
			Id = "Common",
			Odds = 60,
			Babies = table.freeze({
				"Dewdrop",
				"Puddle",
				"Sprout",
				"Pebbleberry",
				"Toastie",
				"Mossbun",
				"Drizzle",
				"Crumb",
				"Pudding Pip",
				"Bloop",
				"Snackle",
				"Marshmallo",
				"Teacup",
				"Lintball",
			}),
			IntervalSeconds = 4,
			MassShare = 0.25,
			PopPayoutBonus = 0,
		}),
		table.freeze({
			Id = "Uncommon",
			Odds = 25,
			Babies = table.freeze({
				"Gumball",
				"Fizzlet",
				"Waffleby",
				"Sorbetto",
				"Picklet",
				"Kettlebop",
				"Bramble",
				"Lilypad",
				"Cocoa Drop",
				"Zigzag",
				"Sneezle",
				"Cloudlet",
			}),
			IntervalSeconds = 3,
			MassShare = 0.3,
			PopPayoutBonus = 0,
		}),
		table.freeze({
			Id = "Rare",
			Odds = 10,
			Babies = table.freeze({
				"Mochi",
				"Glimmer",
				"Prismo",
				"Lava Lump",
				"Snowglobe",
				"Zapple",
				"Moonmelon",
				"Sugarcube",
				"Tidepool",
				"Pinwheel",
			}),
			IntervalSeconds = 2.5,
			MassShare = 0.35,
			PopPayoutBonus = 0.05,
		}),
		table.freeze({
			Id = "Epic",
			Odds = 4,
			Babies = table.freeze({
				"Bubblebuns",
				"Starbit",
				"Auroraloo",
				"Tickety",
				"Geodie",
				"Kitewing",
				"Lanternlee",
				"Rumbles",
			}),
			IntervalSeconds = 2,
			MassShare = 0.4,
			PopPayoutBonus = 0.1,
		}),
		table.freeze({
			Id = "Legendary",
			Odds = 1,
			Babies = table.freeze({
				"Nova Bean",
				"Rainbowl",
				"Orbiton",
				"Moonjelly",
				"Sundae Supreme",
			}),
			IntervalSeconds = 1.5,
			MassShare = 0.5,
			PopPayoutBonus = 0.2,
		}),
		-- Mythic (#361): Odds 0, so no egg ever hatches one. Each is a free goal reward only.
		table.freeze({
			Id = "Mythic",
			Odds = 0,
			Babies = table.freeze({ "Gloopstar Jr", "Bitty Bang", "Everbloom", "Greatling" }),
			IntervalSeconds = 1.5,
			MassShare = 0.5,
			PopPayoutBonus = 0.2,
		}),
	}),
	-- Golden Egg (issue #279): bought with coins only, hatches a baby from BabyRarities right away.
	-- Price sits between a tier-3 POP (1,200) and a tier-4 POP (4,800): a mid-game treat.
	-- Odds are percent per rarity Id (no Commons) and must sum to 100; they are shown before buying.
	-- Every PityEvery-th Golden Egg rolls only Epic and Legendary, keeping their relative odds.
	GoldenEgg = table.freeze({
		Price = 2500,
		Odds = table.freeze({ Uncommon = 60, Rare = 28, Epic = 10, Legendary = 2 }),
		PityEvery = 10,
		PityMinRarity = "Epic",
		ConfirmSeconds = 3,
	}),
	-- Leash pets (#244): cosmetic only. Equipped babies trail behind their owner on a Beam.
	-- Pets follow (#360): the first baby a player gets is equipped for them; the cap is BabySlots.
	LeashFollowDistance = 4.5, -- studs from the owner's root to every pet on the arc
	LeashArcStepDegrees = 32, -- angle between neighbours on the arc behind the owner
	LeashFloatOffset = -1.2, -- pet height relative to the owner's root
	LeashBobHeight = 0.4, -- idle float while the owner stands still
	LeashBobSpeed = 3,
	LeashHopHeight = 0.9, -- hop while the owner walks
	LeashHopSpeed = 9, -- radians/s; abs(sin) gives about 3 hops a second
	LeashHopMinSpeed = 2, -- owner walking faster than this (studs/s) = hop instead of float
	LeashIdleFaceSeconds = 2, -- owner stopped this long = pets turn to face them and hop
	LeashIdleHopSpeed = 5, -- radians/s for that idle hop
	BabyAnimSeconds = 1.2, -- one play of a species' signature move (BabyAnims)
	BabyAnimEverySeconds = 8, -- one pet per player plays its move this often
	LeashSmoothing = 8, -- higher = snappier follow
	LeashSnapDistance = 60, -- farther than this (teleport, respawn) = jump, not glide
	LeashOrbitNearStuds = 3, -- owner touching their own blob = pets orbit it instead
	LeashThrowVisibleStuds = 30, -- following pets this close to the blob still show their throws
	LeashOrbitHysteresisStuds = 3, -- extra room before leaving orbit, stops edge flicker
	LeashMaxVisibleStuds = 60, -- other players' pets past this from the camera go cheap
	LeashFarUpdateHz = 10,
	LeashBeamWidth = 0.25,
	LeashBeamCurve = 1.5, -- droop of the leash
	LeashGlowRange = 10,
	BabyHatchMoveSeconds = 1,
	LeashLooks = table.freeze({
		Common = table.freeze({
			SizeScale = 1,
			GlowBrightness = 0,
			ParticleRate = 0,
			LeashColor = Color3.fromRGB(220, 202, 250),
		}),
		Uncommon = table.freeze({
			SizeScale = 1.1,
			GlowBrightness = 0,
			ParticleRate = 0,
			LeashColor = Color3.fromRGB(144, 255, 199),
		}),
		Rare = table.freeze({
			SizeScale = 1.2,
			GlowBrightness = 1,
			ParticleRate = 0,
			LeashColor = Color3.fromRGB(137, 213, 255),
		}),
		Epic = table.freeze({
			SizeScale = 1.35,
			GlowBrightness = 1.5,
			ParticleRate = 5,
			LeashColor = Color3.fromRGB(227, 166, 255),
		}),
		Legendary = table.freeze({
			SizeScale = 1.5,
			GlowBrightness = 2.5,
			ParticleRate = 10,
			LeashColor = Color3.fromRGB(255, 219, 120),
		}),
		Mythic = table.freeze({
			SizeScale = 1.6,
			GlowBrightness = 3,
			ParticleRate = 14,
			LeashColor = Color3.fromRGB(120, 255, 240),
		}),
	}),
	-- Walk-Fed Leash Blobs (issue #245): the server counts how far you walk with a Blob Baby
	-- equipped. A full charge is delivered as ONE feeding burst when you reach your own blob.
	-- Charge runs 0..WalkChargeMax. Burst mass = food mass x DeliveryMassMultiplier. With the
	-- caps below that is at most 3 x 4 foods a minute = 0.20 foods/s, equal to an Epic helper
	-- (0.4 x food every 2 s); hand feeding is 2-4 foods/s, so this is a small flat bonus.
	LeashFeed = table.freeze({
		WalkChargePerStud = 0.5, -- 200 studs of walking fills the meter
		WalkChargeMax = 100,
		WalkChargeDecayPerSecond = 2, -- only while standing still
		TeleportStepStuds = 40, -- a bigger jump between samples is a teleport or respawn
		SampleSeconds = 0.5,
		DeliveryRange = 40, -- studs from the edge of your own blob
		DeliveryMassMultiplier = 4,
		DeliveryCooldownSeconds = 15,
		DeliveryMaxPerMinute = 3,
	}),
	BlobBaseSize = 6,
	-- M17: The Nibblet
	NibbletMinSeconds = 360,
	NibbletMaxSeconds = 600,
	NibbletWalkSeconds = 20,
	NibbletHitsToShoo = 3,
	NibbletMaxStaySeconds = 45,
	NibbletSlowMultiplier = 0.5,
	NibbletCrumbBagSeconds = 30,
	NibbletHitRadius = 5,
	NibbletEscapeSeconds = 0.8,
	NibbletEscapeStuds = 6,
	NibbletPollSeconds = 0.25,
	NibbletAlertSeconds = 4,
	NibbletRewardBannerSeconds = 3.5,
	NibbletFrontClearance = 4.5,
	NibbletMinTargetOutward = 8,
	NibbletTargetSide = 5,
	NibbletStartExtraOutward = 10,
	NibbletStartSide = 16,
	-- Studs from the blob's surface (FeedMath), so a giant blob is as easy to feed as a small one.
	FeedRange = 60,
	-- Out-of-range throw feedback (issue #288): floating hint, soft bonk, and a brief arrow to your blob.
	ThrowFeedback = table.freeze({
		TooFarText = "Too far! Walk to your blob",
		MarkerText = "▼ YOUR BLOB",
		CooldownSeconds = 1,
		GuideSeconds = 2.5,
		BeamWidth = 0.8,
		MarkerLift = 4,
		MarkerBob = 0.6,
		MarkerSize = Vector2.new(150, 38),
		WobbleAngles = table.freeze({ -8, 8, -5, 5, 0 }),
		WobbleStepSeconds = 0.04,
	}),
	-- Measured from the PopButton beside the blob; 64 reaches the spawn pad (60 studs away).
	PopPromptRange = 64,
	PopPromptHoldSeconds = 0.35,
	PopPromptHoldGraceSeconds = 0.08,
	AimConeDegrees = 35,
	CooldownTolerance = 0.05,
	-- Living Blob & Yum Combo (M14).
	YumComboWindowMultiplier = 1.6,
	YumComboMassPerStack = 0.01,
	YumComboMaxBonus = 0.5,
	BlobHungrySeconds = 15,
	BlobSleepySeconds = 60,
	BlobSleepyDistance = 60,
	BlobStuffedRatio = 0.75,
	BlobProudSeconds = 3,
	BlobHappySeconds = 3, -- happy right after a feed
	BlobFrenzyHappyFeeders = 3, -- this many frenzy feeders keep the blob happy
	BlobMoodRefreshSeconds = 2, -- server rescans which player owns which blob
	BlobMoodTickSeconds = 0.25, -- server mood and owner-distance check rate
	HelperCoinShare = 0.5,
	Party = table.freeze({ MinFriends = 3, HelperCoinBonus = 0.05 }),
	-- Feeding Frenzy, Best Buddies, and Twin POP
	FrenzyWindowSeconds = 10,
	FrenzyMultipliers = table.freeze({ 1, 1.25, 1.5, 2 }),
	BuddyCoinBonus = 0.1,
	BuddyCoinBonusMax = 0.3,
	BuddyHelperShare = 0.75,
	TwinPopWindowSeconds = 5,
	TwinPopBonus = 0.25,
	TestFriends = false,
	SnackStormSeconds = 60,
	SnackStormMassMultiplier = 3,
	CoinPileIncomeSeconds = 300,
	-- Robux coin packs (PurchaseConfig.CoinPacks): seconds of the buyer's current throw income
	-- each grants, the fallback price shown if GetProductInfo fails, and an optional small tag.
	CoinPacks = table.freeze({
		{ Key = "SnackBag", Name = "Snack Bag", Seconds = 1200, Robux = 79 },
		{
			Key = "CoinBucket",
			Name = "Coin Bucket",
			Seconds = 3600,
			Robux = 199,
			Tag = "Good value",
		},
		{
			Key = "TreasureChest",
			Name = "Treasure Chest",
			Seconds = 10800,
			Robux = 449,
			Tag = "Best deal",
		},
	}),
	AutoThrowRequiresOnPlot = true,
	-- Daily Streak 2.0 (M5): tier-scaling payout baseline, weekly streak savers, and Day 7 hat id.
	DailyScaleBasePayout = 600,
	DailyWeeklySavers = 1,
	DailyDay7HatId = "StreakStar",
	-- Roblox badge asset IDs from Creator Hub → Badges. 0 = not set yet; server skips award silently.
	Badges = table.freeze({
		FirstPop = 0,
		Pop100 = 0,
		AllTiers = 0,
		DexRowClaimed = 0,
		StreakDay7 = 0,
	}),

	DailyRewards = { 100, 250, 500, 1000, 2000, 4000, 8000 },
	-- 28-day daily login milestone (issue #296): exclusive Legendary baby blob, granted once.
	DailyGoal = table.freeze({
		Days = 28,
		BabyId = "Sunbeam Blob",
		Rarity = "Legendary",
	}),

	-- Daily Task Board (issue #298): 3 daily tasks from Pool; finish all 3 for a free egg.
	TaskBoard = table.freeze({
		BonusHatId = "TaskRosette",
		Count = 3,
		RateLimit = 2,
		VisitRadius = 28, -- studs from another plot's spawn/pad to count as a visit
		PollSeconds = 1,
		ToastSeconds = 3,
		Pool = table.freeze({
			table.freeze({
				Id = "feed_50",
				Kind = "feed",
				Title = "Snack Time!",
				Goal = "Feed your blob 50 times",
				Target = 50,
				Coins = 200,
			}),
			table.freeze({
				Id = "coins_180",
				Kind = "coins",
				Title = "Collect Coins!",
				Goal = "Earn 180 coins",
				Target = 180,
				Coins = 200,
			}),
			table.freeze({
				Id = "visit_3",
				Kind = "visit",
				Title = "Plot Explorer!",
				Goal = "Visit 3 other plots",
				Target = 3,
				Coins = 250,
			}),
			table.freeze({
				Id = "pop_2",
				Kind = "pop",
				Title = "POP Party!",
				Goal = "POP your blob 2 times",
				Target = 2,
				Coins = 300,
			}),
			table.freeze({
				Id = "hatch_1",
				Kind = "hatch",
				Title = "Egg Hatcher!",
				Goal = "Hatch an egg",
				Target = 1,
				Coins = 300,
			}),
			table.freeze({
				Id = "upgrade_1",
				Kind = "upgrade",
				Title = "Power Up!",
				Goal = "Buy a food or arm upgrade",
				Target = 1,
				Coins = 250,
			}),
		}),
		-- Starter chain (issue #363): new players walk these steps in order, one at a time in
		-- the tracker. Each pays on completion (Egg = also a free nest egg); then the daily tasks
		-- take over. Kinds: feed, pop, upgrade, coins, hatch, area (stand in a home area), dex.
		Starter = table.freeze({
			table.freeze({
				Id = "s_feed",
				Kind = "feed",
				Title = "Snack Time!",
				Goal = "Feed your blob 10 times",
				Target = 10,
				Coins = 50,
				Egg = false,
			}),
			table.freeze({
				Id = "s_pop",
				Kind = "pop",
				Title = "First POP!",
				Goal = "Fill your blob and POP it!",
				Target = 1,
				Coins = 100,
				Egg = false,
			}),
			table.freeze({
				Id = "s_upgrade",
				Kind = "upgrade",
				Title = "Power Up!",
				Goal = "Buy your first upgrade",
				Target = 1,
				Coins = 100,
				Egg = false,
			}),
			table.freeze({
				Id = "s_pop2",
				Kind = "pop",
				Title = "POP Streak!",
				Goal = "POP 2 more times",
				Target = 2,
				Coins = 150,
				Egg = false,
			}),
			table.freeze({
				Id = "s_area",
				Kind = "area",
				Title = "Explorer!",
				Goal = "Visit a fun area by the plaza",
				Target = 1,
				Coins = 100,
				Egg = false,
			}),
			table.freeze({
				Id = "s_dex",
				Kind = "dex",
				Title = "Blob Collector!",
				Goal = "Tap More, then open Blobdex",
				Target = 1,
				Coins = 50,
				Egg = false,
			}),
			table.freeze({
				Id = "s_coins",
				Kind = "coins",
				Title = "Coin Rush!",
				Goal = "Earn 500 coins for an egg",
				Target = 500,
				Coins = 150,
				-- Egg right before the hatch step, so an earlier hatch can never strand the chain.
				Egg = true,
			}),
			table.freeze({
				Id = "s_hatch",
				Kind = "hatch",
				Title = "New Blob!",
				Goal = "Hatch your egg in My Blobs",
				Target = 1,
				Coins = 200,
				Egg = false,
			}),
		}),
		CelebrateSeconds = 1.6, -- tracker shows "Step done!" this long before the next step
	}),

	-- Snack-While-Away (F3): an offline blob fills from empty to full (PopMass) in
	-- OfflineFillHours. Offline time past that adds nothing, and no coins are earned offline.
	OfflineFillHours = 4,
	-- Away time shorter than this shows no welcome-back card.
	OfflineCardMinSeconds = 60,
	-- How often the server writes LastOnline into the profile (it is also written on leave).
	OfflineStampSeconds = 60,
	-- The card's "away for" text stops counting here (30 days).
	OfflineShownMaxSeconds = 30 * 24 * 3600,

	-- Picture boards and plaza props (issue #335, MapBoards.luau / MapBell.luau). Plaza spots sit on
	-- the leaderboards' ring (r 38) between the 45° paths; 67.5/112.5/157.5° hold the update sign and boards.
	MapBoards = table.freeze({
		PlazaRadius = 38,
		Angles = table.freeze({
			Bounce = 22.5,
			HowTo = -22.5,
			NextWorld = -67.5,
			Tasks = -112.5,
			Fun = -157.5,
		}),
		BoardSize = Vector3.new(10, 6.5, 0.5),
		BoardLift = 2.5, -- ground to the board's bottom edge
		ViewDistance = 110,
		GateSideStuds = 14, -- gate boards: beside the arch (half width 6.3) and the lodge stair corridor (8)
		GateForwardStuds = 3, -- toward arriving players
		FunSideStuds = 4, -- bell and confetti button stand this far either side of the Fun spot
		BounceSize = 8,
		BouncePower = 90, -- FlopController launch speed; the MegaPad is 205
		BellReach = 14, -- server distance check (prompt range is 10)
		BellCooldownSeconds = 10,
		SparkleSeconds = 20,
		ConfettiCount = 40,
		ConfettiCooldownSeconds = 1.5,
		BuildDelaySeconds = 3, -- after WorldGates appears, so the overlap check sees the gates
	}),
	PlazaLeaderboards = table.freeze({
		Rows = 10,
		WriteSeconds = 300,
		RefreshSeconds = 120,
		Attempts = 3,
		BackoffSeconds = 2,
		BoardSize = Vector3.new(14, 11, 0.6),
		ViewDistance = 75,
		PopsPosition = Vector3.new(-14.5, 6.5, 35),
		-- Between the -X path and the SW diagonal (157.5°), next to the Pops board. 112.5° and 67.5° hold Pops and the update sign.
		SizePosition = Vector3.new(-35, 6.5, 14.5),
	}),
	LeaderboardHudRows = 3,
	LeaderboardPollSeconds = 1,

	Tutorial = table.freeze({
		RefreshSeconds = 0.1,
		BeamWidth = 0.8,
		HintHeightPx = 64, -- room for the feed action and the POP payoff on small phones
		HintMinTextPx = 16,
		HintMaxTextPx = 22,
		ChipWidthPx = 64,
		SkipWidthPx = 62,
		GoalBannerSeconds = 2.6,
		UpgradeTimeoutSeconds = 45,
		BubbleHeightPx = 44,
		BubbleMaxWidthPx = 156,
		BubbleBobPx = 5,
		BubbleBobSeconds = 0.55,
		FeedTargetSize = Vector2.new(104, 32),
		FeedTargetOffsetPx = Vector2.new(26, 12), -- beside the mouth, clear of the top HUD
		FeedTargetMaxDistance = 85, -- counts the camera's distance as well as the player's
		SpawnAdvance = 18, -- toward the blob, ahead of the lantern behind PlotSpawn
		SpawnFocusHeight = 4, -- keep the blob below the banner stack in the opening view
	}),

	-- Inviter thank-you (issue #150): coins when a referred friend gets their first POP.
	Referrals = {
		InviterThanksCoins = 250,
		InviterThanksPerDay = 5,
		InviterThanksToastSeconds = 4,
		-- Buddy Burger (idea #9): the inviter gets one after this many rewarded joins. It is a
		-- free snack for the Snack Bag, never in the stand's stock (Chance 0) and never sold.
		BuddyBurgerMilestone = 3,
		BuddyBurger = table.freeze({
			Id = "BuddyBurger",
			Name = "Buddy Burger",
			Chance = 0,
			Kind = "MassCharges",
			Charges = 10,
			Multiplier = 3,
			PriceMultiplier = 0,
		}) :: SnackSpecial,
	},

	-- Blob baby gift (idea #22): once per Pacific day a player can leave a friend a blob baby.
	BabyGift = {
		FriendCoins = 150,
		GiverCoins = 50,
		-- The client prompt shows closer than the server accepts, so lag never rejects a tap.
		PromptDistance = 14,
		MaxDistance = 30,
		PollSeconds = 2,
		HoldSeconds = 0.4, -- prompt hold, so a stray tap does not use up today's gift
	},

	-- Invites (M8): when the Invite button shows, and the one-time referral reward.
	Invites = {
		CooldownSeconds = 300, -- the Invite button shows at most once per 5 minutes
		ShowSeconds = 15, -- it hides by itself after this long
		-- Brought back after a panel closes, it stays at least this long.
		MinResumeSeconds = 3,
		-- Ids that are Wardrobe items (BuddyCap) are granted by Referrals; the real Buddy Burger
		-- snack goes to the inviter (Config.Referrals.BuddyBurgerMilestone).
		ReferralRewardIds = { "BuddyBurger", "BuddyCap" },
	},

	-- Join popup queue: center cards open one at a time, lowest Priority first.
	PopupQueue = {
		GapSeconds = 0.4, -- pause between one card closing and the next opening
		PollSeconds = 0.1, -- how often the queue checks whether it may open the next card
		-- Startup cards arrive over a few frames; the first waits this long so priority wins.
		StartupGatherSeconds = 1,
		Priority = {
			Welcome = 0, -- the Welcome card (with the update notes) always goes first
			PickBlob = 1, -- first join only, after the first POP tutorial
			WelcomeBack = 2,
			DailyGift = 3,
			Invite = 4,
		},
		-- These cards open even while the first-POP tutorial holds the others back.
		SkipsTutorialWait = {
			Welcome = true,
		},
		-- A card still waiting after this long is dropped (the moment has passed).
		StaleSeconds = {
			Invite = 30,
		},
	},

	-- Welcome card on join (issue #295, hero blob polish #322). Its notes are LiveOps.WhatsNew.
	Welcome = table.freeze({
		MaxSize = Vector2.new(460, 440), -- card cap on big screens; phones use SafeScale of the safe area
		SafeScale = 0.92, -- keeps the card (and tilted back sheet) inside the phone safe area
		CompactHeightPx = 340, -- tighten header/button chrome on short landscape phones
		TitlePx = 48, -- title strip height on tall viewports
		CompactTitlePx = 40, -- title strip height on landscape phones
		ButtonPx = 52, -- Play! row height on tall viewports (thumb target >= 44 px)
		CompactButtonPx = 48, -- Play! row height on landscape phones (thumb target >= 44 px)
		WhatsNewWidthPx = 64, -- keeps "What's new" readable on two lines even on compact rows
		HelloPx = 26, -- welcome line height on tall viewports; the hero blob gets the rest
		CompactHelloPx = 22, -- welcome line height on landscape phones
		InnerGapPx = 4, -- tight gap around the hero viewport so the blob fills the card
		SheetTilt = -3,
		CompactSheetTilt = -1, -- keeps the decorative backing inside short safe areas
		CameraFov = 40,
		CameraDistanceMultiplier = 1.62, -- close hero framing (~89% tall) without clipping the bob
		NotesTextPx = 20,
		LoadingWaitSeconds = 15, -- waits for the loading screen to fade, at most this long
		SwayRadians = 0.35, -- the live blob turns gently left and right
		SwaySeconds = 3,
		BobStuds = 0.3,
	}),

	-- First-join starter blob picker (issue #300): 4 free cosmetic looks, chosen once.
	StarterBlobs = table.freeze({
		DefaultId = "ClassicPink",
		-- Saves from before the picker get Lime: it matches the old green Tier 1 blob, so nothing changes for them.
		ReturningId = "Lime",
		RateLimit = 2,
		MaxSize = Vector2.new(460, 420),
		TitlePx = 56,
		ButtonPx = 56,
		BounceScale = 1.08,
		BounceSeconds = 0.22,
		Looks = table.freeze({
			table.freeze({
				Id = "ClassicPink",
				Name = "Classic Pink",
				Color = Color3.fromRGB(255, 120, 193),
			}),
			table.freeze({
				Id = "OceanBlue",
				Name = "Ocean Blue",
				Color = Color3.fromRGB(80, 159, 255),
			}),
			table.freeze({ Id = "Lime", Name = "Lime", Color = Color3.fromRGB(92, 235, 107) }),
			table.freeze({
				Id = "SunnyYellow",
				Name = "Sunny Yellow",
				Color = Color3.fromRGB(255, 212, 59),
			}),
		}),
	}),

	-- LiveOps (M10). Every weekly publish: bump Version, set LiveOps.ReleasedOn to the
	-- Pacific date of the publish, and rewrite LiveOps.WhatsNew.
	Version = "0.10.0",
	-- M13 Snack Stand
	SnackStandRestockSeconds = 300,
	SnackStockToastSeconds = 3,
	SnackStandSlots = 3,
	SnackBagMaxSlots = 4,
	SnackStandMinBaseCost = 20,
	ScheduleOffsetSeconds = 0,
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
		-- Countdown/banner refresh cadence; under 1 s so displayed seconds never skip.
		PollSeconds = 0.25,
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
		-- Only these UserIds see the Start Feast button, and the server checks it again.
		AdminUserIds = { 12075430691 }, -- thenunion (owner)
		FeastTopic = "GiantFeast",
		MessagingRetryAttempts = 3,
		MessagingRetrySeconds = 5,
		-- New players finish the tutorial first; set true to test the card in Studio.
		ShowWhatsNewToNewPlayers = false,
		-- Shown by the Welcome card's What's new button (under "What's new in v<Version>").
		WhatsNew = {
			"A countdown sign in the plaza shows when the next update lands.",
			"Every Saturday at 8:30 AM Pacific: the Giant Feast! Blobs grow 2x.",
			"Check back each Saturday for new foods, blobs and events.",
		},
	},

	-- Mega POP Hour: every day at a fixed Pacific time, every POP's Mega POP effect is boosted.
	MegaPopHour = table.freeze({
		StartHour = 19,
		StartMinute = 0,
		WindowMinutes = 10,
		-- Minutes before the window when the top banner starts a countdown tease.
		TeaseMinutes = 30,
		-- Multiplier on MegaPopMath grow during the window (more confetti, coins and goo).
		EffectScale = 1.5,
		-- Added to workspace:GetServerTimeNow() on the server only. In Studio, set this so
		-- "now" lands inside 7:00-7:10 PM Pacific (e.g. shift forward by an hour).
		TimeOffsetSeconds = 0,
		AnnounceMessage = "MEGA POP HOUR! Mega POPs are extra big!",
		AnnounceSeconds = 5,
	}),

	-- New Year Blob Drop: on this Pacific date the Daily gift coins are multiplied and the
	-- client shows fireworks. To test in Studio, set Month/Day to today's Pacific date.
	NewYear = {
		Month = 1,
		Day = 1,
		DailyGiftMultiplier = 2,
		BannerText = "Happy New Year! Daily gift is doubled today.",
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
	-- M16: Sky Snacks weather, aligned to UTC.
	WeatherEverySeconds = 600,
	WeatherOffsetSeconds = 300,
	WeatherSeconds = 60,
	WeatherWarningSeconds = 30,
	WeatherSyncSeconds = 0.5,
	LoopWarnSeconds = 60, -- a failing server loop warns at most this often
	WeatherPartyToastSeconds = 4,
	WeatherCooldownFloor = 0.18,
	WeatherTypes = table.freeze({
		table.freeze({
			Id = "SprinkleShower",
			Name = "Sprinkle Shower",
			Chance = 40,
			MassMultiplier = 2,
			CoinMultiplier = 1,
			CooldownMultiplier = 1,
		}),
		table.freeze({
			Id = "SugarBreeze",
			Name = "Sugar Breeze",
			Chance = 25,
			MassMultiplier = 1,
			CoinMultiplier = 1,
			CooldownMultiplier = 0.7,
		}),
		table.freeze({
			Id = "GoldenHour",
			Name = "Golden Hour",
			Chance = 25,
			MassMultiplier = 1,
			CoinMultiplier = 2,
			CooldownMultiplier = 1,
		}),
		table.freeze({
			Id = "JellyDrizzle",
			Name = "Jelly Drizzle",
			Chance = 10,
			MassMultiplier = 1,
			CoinMultiplier = 1,
			CooldownMultiplier = 1,
		}),
	}),
	WeatherScheduleOffsetSeconds = 0,
	-- Central bonus caps (issue #72). Rules and math: src/shared/Bonuses.luau.
	-- Temporary buffs (Feast, Snack Storm, weather, Snack Stand items, Frenzy, Best Buddies)
	-- ADD their percentages. Progression (Big Bang, mutation, babies) and the Yum Combo
	-- multiply. Each stack is capped here BEFORE paid passes; Double Coins then multiplies
	-- after the cap, so the pass always pays exactly x2 (max with the pass = cap x 2).
	Bonuses = {
		-- Typical big stack: combo x1.5 x (1 + Storm 2 + Feast 1 + weather 1 + Jelly 3
		-- + Frenzy 1) = x13.5. Comet Cupcake + full combo = 1.5 x 10 = x15.
		GrowthCap = 15,
		-- (1 + Buddies 0.3 + Golden Hour 1 + Fizzy Soda 1) x 4 Big Bangs 2.0 = x6.6.
		-- With Double Coins: x13.2. World multipliers (up to Bubble Lagoon x4.5) also stack under this cap,
		-- so buffed players hit 8 (16 with Double Coins) — the cap is the intended ceiling.
		CoinsCap = 8,
		-- Starry 10 x 2 Big Bangs 1.5 x (1 + Sprinkles 1) = x30. With Double Coins: x60.
		PopCap = 30,
	},
	-- The Great Gloop (M18, issue #80): the whole server feeds the giant in the plaza.
	-- Rules and math: src/shared/GloopMath.luau. Server: src/server/GreatGloop.luau.
	GreatGloop = {
		-- Wakes at OffsetSeconds past each EverySeconds slot, on the UTC clock, so every
		-- server wakes together. 3600 / 1200 = on the hour at :20. The masterplan's three a
		-- hour (:00, :20, :40) is EverySeconds = 1200, OffsetSeconds = 0.
		EverySeconds = 3600,
		OffsetSeconds = 1200,
		AwakeSeconds = 180,
		-- The server-wide "wakes in 0:59" banner starts this long before it wakes.
		WarningSeconds = 60,
		-- The popped or napping result stays on screen this long.
		ResultSeconds = 10,
		ButtonFeedbackSeconds = 2,
		-- Peek strip in the 6px gap under the Upgrades row (y 80) and above TopBanners (y 86).
		WarningHudDisplayOrder = 0,
		WarningHudOffsetY = 82,
		WarningHudHeight = 22,
		Fx = {
			SleepBreathSeconds = 5.2,
			SleepSwell = 0.03,
			AwakeBreathSeconds = 1.4,
			AwakeSwell = 0.05,
			FirstBlinkSeconds = 1,
			BlinkInterval = NumberRange.new(2, 5),
			BlinkSeconds = 0.13,
			EyeEase = 6,
			ChompSquash = 0.08,
			ChompDecay = 7,
			TrembleFrequency = 40, -- radians per second
			PopHideSeconds = 1.2,
			PopRegrowSeconds = 1.5,
			BurpSeconds = 0.6,
			YawnOpenSeconds = 0.32,
			YawnHoldSeconds = 0.6,
			YawnSettleSeconds = 0.38,
			YawnSquash = 0.07,
			YawnSoundVolume = 0.32,
			YawnSoundSpeed = 1.15,
		},
		-- Goal = this many seconds of every player's combined throw rate (mass per second
		-- from their own food and arm), never below MinGoal. 90 of the 180 awake seconds.
		GoalSeconds = 90,
		SoloGoalSeconds = 30, -- time at full throw speed, leaving room to aim and reposition
		MinGoal = 30,
		-- The Throw remote's owner id for the Gloop. Real UserIds are positive and Studio
		-- test players are negative, so 0 is never a player.
		TargetId = 0,
		-- Throws must come from within this many studs of the mouth (the plaza ring).
		Range = 60,
		TickSeconds = 0.25,
		LeaderboardRows = 5,
		-- Squad chip (issue #23): friends feeding with you, under the top board. Max friend rows.
		SquadMaxFriends = 3,
		-- Admins (Config.LiveOps.AdminUserIds) can wake it now, once per cooldown, on their
		-- own server.
		AdminCooldownSeconds = 60,
		-- A POP awards tokens and a free roll starting at MinRewardHits. MinHits unlocks
		-- the larger coin payout. Fewer hits or a nap pay coins based on your share of the bar.
		MinRewardHits = 1,
		MinHits = 5,
		-- Seconds of the helper's own throwing income, paid through Bonuses (Big Bang and
		-- Double Coins). Floor for every helper who reaches MinHits, plus up to PopShareSeconds for feeding
		-- MaxShareRatio times a fair share (goal / helpers) or more.
		PopFloorSeconds = 180,
		PopShareSeconds = 120,
		MaxShareRatio = 2,
		NapSeconds = 60,
		PopTokens = 1,
		-- Free cosmetic chances for each POP helper, in percent (shown on screen). An item
		-- already owned turns into an extra Gloop Token instead.
		Prizes = {
			{ Id = "GloopEarmuffs", Name = "Gloop Earmuffs", Chance = 10 },
			{ Id = "GloopPuddle", Name = "Gloop Puddle theme", Chance = 5 },
		},
		-- The giant Mega POP: piece counts are Config.MegaPop's x PopScale, capped at
		-- PopMaxParts (kept under MegaPop.MaxLivePieces so nothing else starves).
		PopScale = 3,
		PopMaxParts = 300,
		PopHeight = 60,
	},
	-- Surprise drops (issue #78): free gifts that fall on your plot while the bar fills.
	-- They are free, random rewards, so the odds below are shown in the in-game info panel.
	SurpriseDrops = {
		-- A new drop every MinSeconds to MaxSeconds while you stand on your own plot.
		MinSeconds = 20,
		MaxSeconds = 40,
		MaxPerPlot = 2,
		-- A drop despawns this long after it lands, and starts to blink at FadeSeconds.
		LifetimeSeconds = 20,
		FadeSeconds = 15,
		FallSeconds = 1.8,
		FallHeight = 45,
		-- Walk-in grabs: the character's root must be this close to the drop.
		TouchRange = 8,
		-- Tap or click grabs: the character's root must be this close to the drop.
		TapRange = 28,
		-- Grab requests (taps) a player may send per second (RemoteGuard).
		GrabRatePerSecond = 4,
		HitboxSize = 4,
		-- Landing spot (all in studs). Spots are sampled from the ring between the blob and
		-- the pad edge (see DropMath.PickSpot), then from the front apron when the pad is full. EdgeMargin is half the hitbox, so the drop
		-- sits fully on the pad. The blob and the POP and spawn pads keep out only their own
		-- footprint plus the drop's reach plus these small clearances, so drops still land on
		-- a 40x40 pad late in the fill (DropMath.spec has the worked tier-2 check).
		EdgeMargin = 2,
		BlobClearance = 1,
		PadClearance = 0.5,
		DropSpacing = 7,
		SpotTries = 60,
		-- Front apron (DropMath.PickApronSpot): once the blob covers the pad (tiers 3-6 late
		-- in the fill), drops land on the grass in front of the blob, toward PlotSpawn.
		-- ApronOuter is measured from BlobAnchor and stays under the 53.58-stud midpoint to
		-- the neighbor plots. ApronHalfAngle (degrees) is how far around from the outward
		-- direction a drop may land. ApronSpawnReach keeps it within tap range of a player on
		-- the spawn pad (TapRange minus a little slack). ApronPadClearance keeps the hitbox
		-- off the pad and its 1.2-stud border trim. Off-pad drops sit on the ground at GroundY.
		ApronOuter = 52,
		ApronHalfAngle = 60,
		ApronSpawnReach = 24,
		ApronPadClearance = 1.7,
		GroundY = 0,
		-- Drop timers tick and friends may grab while standing this close (X/Z) to the
		-- owner's BlobAnchor: the whole plot, apron included, but not a neighbor's plot.
		PlotZoneRadius = 52,
		StandHeight = 14, -- studs above the pad top, including jumps
		PollSeconds = 0.25,
		StudioWarningSeconds = 30,
		-- Kinds and their weights (out of 100, so each weight is its percent chance). The
		-- total must be above 0 or no drops fall; the odds panel always adds up to 100%.
		Kinds = {
			{ Id = "SnackPile", Name = "Snack Pile", Weight = 45 },
			{ Id = "CoinBag", Name = "Coin Bag", Weight = 35 },
			{ Id = "GiftBox", Name = "Gift Box", Weight = 17 },
			{ Id = "GoldenSnack", Name = "Golden Snack", Weight = 3 },
		},
		-- A Snack Pile adds this share of the current POP mass (0.06 = 6% of the bar).
		SnackMassShare = 0.06,
		-- A Coin Bag pays this many seconds of your normal throwing income, through Bonuses.
		CoinIncomeSeconds = 25,
		-- A Gift Box opens into a Snack Pile or a Coin Bag at this many times the value.
		GiftMultiplier = 2.5,
		GiftSnackWeight = 50,
		GiftCoinWeight = 50,
		-- Golden Snack: a temporary "Yum!" growth buff (adds +100% growth, see Bonuses).
		YumName = "Yum!",
		YumGrowthMultiplier = 2,
		YumSeconds = 30,
		-- Client sounds (names in Config.Sounds).
		SnackSound = "Chomp",
		NoticeSound = "Click", -- for the "Notice" kind (village treats' "You already have one")
		CoinSound = "CoinShower",
		GiftSound = "PopBalloon",
		GoldenSound = "TierSparkle",
		LandSound = "Boing",
	},
	-- M20: Big Bang rebirth and shapes
	BigBangCoinBonus = 0.25,
	BigBangMassGrowth = 1.4,
	BigBangShapes = table.freeze({ "Round", "Star", "Cube", "Heart", "Cloud", "Bean" }),
	BigBangRateLimit = 0.1,
	SelectShapeRateLimit = 2,
	BigBangShrinkSeconds = 0.65,
	BigBangDotScale = 0.08,
	BigBangFlashLeadSeconds = 0.1,
	BigBangBlinkDelaySeconds = 0.25,
	BigBangBlinkSeconds = 0.13,
	BigBangFlashSeconds = 0.4,
	BigBangBannerSeconds = 2.5,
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
		-- Free items are owned by everyone. Others are granted by other systems via Wardrobe.Grant
		-- and carry a short How line shown when a player taps a locked tile (#291).
		Hats = {
			{ Id = "Sprout", Name = "Sprout", Free = true },
			{ Id = "TaskRosette", Name = "Task Rosette", How = "Claim the daily Task Board bonus" },
			{ Id = "StreakStar", Name = "Streak Star", How = "7-day daily streak" },
			{ Id = "BuddyCap", Name = "Buddy Cap", How = "Join through a friend's invite" },
			{ Id = "GlitterBow", Name = "Glitter Bow", How = "Fill Sparkly row in Blobdex" },
			{ Id = "Crown", Name = "Crown", How = "POP 10 blobs in its Weekly Limited week" },
			{ Id = "ChefHat", Name = "Chef Hat", How = "POP 10 blobs in its Weekly Limited week" },
			{
				Id = "PropellerCap",
				Name = "Propeller Cap",
				How = "POP 10 blobs in its Weekly Limited week",
			},
			{ Id = "Flower", Name = "Flower", How = "POP 10 blobs in its Weekly Limited week" },
			{
				Id = "PartyHat",
				Name = "Party Hat",
				How = "POP 10 blobs in its Weekly Limited week",
			},
			-- Blob-dex 2.0 row rewards (Config.DexRowRewards); GlitterBow is above.
			{ Id = "ClassicCap", Name = "Classic Cap", How = "Fill None row in Blobdex" },
			{ Id = "JellyCrown", Name = "Jelly Crown", How = "Fill Jelly row in Blobdex" },
			{
				Id = "SnowflakeBeanie",
				Name = "Snowflake Beanie",
				How = "Fill Frosty row in Blobdex",
			},
			{ Id = "BubbleHalo", Name = "Bubble Halo", How = "Fill Bubbly row in Blobdex" },
			{ Id = "StarryTiara", Name = "Starry Tiara", How = "Fill Starry row in Blobdex" },
			-- The Great Gloop prize (Config.GreatGloop.Prizes); never sold.
			{ Id = "GloopEarmuffs", Name = "Gloop Earmuffs", How = "Feed the Great Gloop" },
			-- Blob Pass Season 1 top prizes (Config.BlobPass.Tiers).
			{ Id = "StarBeret", Name = "Star Beret", How = "Reach Tier 10 in Blob Pass" },
			{
				Id = "FrostCrown",
				Name = "Frost Crown",
				How = "Reach Tier 10 in Blob Pass Premium",
			},
		},
		-- Robux themes name a PurchaseConfig.Themes key; id 0 there keeps them disabled.
		Themes = {
			{ Id = "Classic", Name = "Classic", Free = true },
			{ Id = "Candy", Name = "Candy", Free = true, Color = Color3.fromRGB(255, 170, 210) },
			{
				Id = "Galaxy",
				Name = "Galaxy",
				Robux = "GalaxyTheme",
				How = "Coming soon",
				Color = Color3.fromRGB(70, 45, 130),
			},
			{
				Id = "Sunset",
				Name = "Sunset",
				Robux = "SunsetTheme",
				How = "Coming soon",
				Color = Color3.fromRGB(255, 140, 80),
			},
			-- Blob-dex 2.0 column rewards (Config.DexColRewards): a pad tint plus a
			-- decoration WardrobeFx builds in the back corner of the plot.
			{
				Id = "CloverPatch",
				Name = "Clover Patch",
				How = "Fill Green column in Blobdex",
				Color = Color3.fromRGB(120, 200, 110),
			},
			{
				Id = "SplashFountain",
				Name = "Splash Fountain",
				How = "Fill Blue column in Blobdex",
				Color = Color3.fromRGB(120, 190, 240),
			},
			{
				Id = "CandyArch",
				Name = "Candy Arch",
				How = "Fill Pink column in Blobdex",
				Color = Color3.fromRGB(255, 190, 220),
			},
			{
				Id = "GoldTrophy",
				Name = "Gold Trophy",
				How = "Fill Gold column in Blobdex",
				Color = Color3.fromRGB(240, 210, 120),
			},
			{
				Id = "StarLantern",
				Name = "Star Lantern",
				How = "Fill Galaxy column in Blobdex",
				Color = Color3.fromRGB(90, 70, 160),
			},
			{
				Id = "RainbowGate",
				Name = "Rainbow Gate",
				How = "Fill Rainbow column in Blobdex",
				Color = Color3.fromRGB(250, 245, 255),
			},
			-- The Great Gloop prize (Config.GreatGloop.Prizes); never sold.
			{
				Id = "GloopPuddle",
				Name = "Gloop Puddle",
				How = "Feed the Great Gloop",
				Color = Color3.fromRGB(170, 130, 250),
			},
		},
	},

	-- Weekly Limited Blob: one Wardrobe item is "Limited this week", earned free by POPping.
	-- The week turns over with Config.LiveOps.UpdateTime (Saturday 9 AM Pacific). The item for a
	-- week is Rotation[weekId % #Rotation + 1]; ids must be Wardrobe hats or themes.
	WeeklyLimited = {
		PopsNeeded = 10,
		Rotation = { "Crown", "ChefHat", "PropellerCap", "Flower", "PartyHat" },
		-- How often servers re-check the week for players who stay online across the reset.
		RefreshSeconds = 30,
	},

	-- Sky Lap course (server SkyLap.luau builds it, SkyLap.client.luau shows it).
	-- Candy arches, no neon: shown only near the start gate (or while flying a lap).
	SkyLap = table.freeze({
		ShowDistance = 40, -- studs from Gate 1; stays hidden from PlazaSpawn (~47) and every plot pad (>=42)
		ArchTube = 1.8, -- arch tube thickness in studs
		ArchSegments = 7, -- straight pieces in the half circle; joints get a ball so it reads round
		ArchStripe = Color3.fromHex("FFF8EA"), -- cream stripe between the candy pieces
		-- Candy palette (issue #281), one per gate in order.
		ArchColors = table.freeze({
			Color3.fromHex("FF85C0"),
			Color3.fromHex("5DC7FF"),
			Color3.fromHex("52E58B"),
			Color3.fromHex("B07CFF"),
			Color3.fromHex("FFB724"),
			Color3.fromHex("FF708C"),
			Color3.fromHex("278BE6"),
			Color3.fromHex("20B45D"),
		}),
	}),

	-- Worlds (issues #301, #321, #332): all-year sequential coin gates and zones.
	-- Coin multipliers apply to feeding via BonusSources regardless of Config.Season.Christmas.
	Worlds = table.freeze({
		RateLimit = 2,
		GateReach = 48, -- server distance check from the gate when buying (matches client sign range)
		EnforceSeconds = 0.5, -- server check interval for locked zones
		PushOutStuds = 6, -- studs in front of the gate where locked players are nudged back
		-- Worlds travel panel (issue #333): Go lands just inside an owned world's gate.
		TravelCooldownSeconds = 3,
		TravelInsideStuds = 3, -- past the gate toward the world (stair foot / island stones)
		TravelLiftStuds = 1, -- drop in slightly above the server gate ground
		List = table.freeze({
			table.freeze({
				Id = "Spawn",
				Name = "Spawn",
				Price = 0,
				CoinMultiplier = 1,
			}),
			table.freeze({
				Id = "SkyIslands",
				Name = "Sky Islands",
				Price = 900,
				CoinMultiplier = 1.5,
				ZoneRadius = 21,
				GateRadius = 22.5, -- outward along Islands.Stones.StartAngle from Deck.Center
			}),
			table.freeze({
				Id = "HillsideLodge",
				Name = "Hillside Lodge",
				Price = 4500,
				CoinMultiplier = 2.25,
				ZoneRadius = 24,
				GateOffsetZ = -31.5, -- clear of stair foot (-28.5) and flanking pines (-29.9)
			}),
			table.freeze({
				Id = "CandyCliffs",
				Name = "Candy Cliffs",
				Price = 20000,
				CoinMultiplier = 3.4,
				ZoneRadius = 24,
				GateOffsetZ = -31.5, -- clear of stair foot (-28.5)
			}),
			table.freeze({
				Id = "BubbleLagoon",
				Name = "Bubble Lagoon",
				Price = 75000,
				CoinMultiplier = 4.5,
				ZoneRadius = 25,
				GateOffsetZ = -31.5, -- clear of boardwalk pier foot (-28.5)
			}),
		}),
		-- Third world (issue #321, CandyCliffs.luau): far (-X, +Z) corner past Plot 4,
		-- matching LodgeMath.LodgeCfg so base, stairs, ground-snap and decor exclusion share one math module.
		CandyCliffs = table.freeze({
			Center = Vector3.new(-214, 0, 214),
			FaceAt = Vector3.new(0, 0, 0),
			HillHeight = 14,
			HillRadii = table.freeze({ 21.5, 17.5, 13.5 }),
			StairStartZ = -28.5,
			StairEndZ = -13.5,
			StairWidth = 6,
			StepCount = 14,
			SkipHillRadius = 26,
			SkipStairHalfX = 8,
			SkipStairExtraZ = 5,
		}),
		-- Fourth world (issue #332, BubbleLagoon.luau): far (-X, -Z) corner past Plot 6,
		-- matching LodgeMath.LodgeCfg so base, boardwalk stairs, ground-snap and decor exclusion share one math module.
		BubbleLagoon = table.freeze({
			Center = Vector3.new(-214, 0, -214),
			FaceAt = Vector3.new(0, 0, 0),
			HillHeight = 4.8,
			HillRadii = table.freeze({ 23.5, 15.5, 12.5 }),
			StairStartZ = -28.5,
			StairEndZ = -12.5,
			StairWidth = 6,
			StepCount = 8,
			SkipHillRadius = 28,
			SkipStairHalfX = 8,
			SkipStairExtraZ = 5,
			CullDistance = 240, -- studs from camera; farther lagoon pauses bubble motion
			RingSpinSpeed = 0.45, -- rad/s for floating bubble rings
			BobStuds = 0.45, -- vertical bob amplitude for floating bubbles and rings
			BobHz = 0.35,
		}),
	}),

	-- Blob Pass (issue #302): free play track + premium game-pass track (PurchaseConfig.Passes.BlobPassPremium).
	-- All rewards are fixed (no paid random rewards). EndsOn is a real Pacific date.
	BlobPass = table.freeze({
		SeasonId = "S1_Winter2026",
		SeasonName = "Winter Blob Pass",
		EndsOn = table.freeze({ Year = 2027, Month = 1, Day = 31, Hour = 9, Minute = 0 }),
		XpPerThrow = 1,
		XpPerPop = 25,
		XpPerTier = 100,
		ClaimRateLimit = 2,
		MaxSize = Vector2.new(460, 480),
		Tiers = table.freeze({
			table.freeze({
				Free = table.freeze({ Kind = "Coins", Amount = 150, Label = "150 Coins" }),
				Premium = table.freeze({ Kind = "Coins", Amount = 300, Label = "300 Coins" }),
			}),
			table.freeze({
				Free = table.freeze({
					Kind = "Snack",
					Id = "CrunchyCarrot",
					Label = "Crunchy Carrot",
				}),
				Premium = table.freeze({ Kind = "Snack", Id = "FizzySoda", Label = "Fizzy Soda" }),
			}),
			table.freeze({
				Free = table.freeze({ Kind = "Coins", Amount = 300, Label = "300 Coins" }),
				Premium = table.freeze({ Kind = "Coins", Amount = 600, Label = "600 Coins" }),
			}),
			table.freeze({
				Free = table.freeze({ Kind = "Snack", Id = "FizzySoda", Label = "Fizzy Soda" }),
				Premium = table.freeze({ Kind = "Snack", Id = "JellyJumbo", Label = "Jelly Jumbo" }),
			}),
			table.freeze({
				Free = table.freeze({ Kind = "Coins", Amount = 500, Label = "500 Coins" }),
				Premium = table.freeze({ Kind = "Coins", Amount = 1200, Label = "1,200 Coins" }),
			}),
			table.freeze({
				Free = table.freeze({ Kind = "Snack", Id = "JellyJumbo", Label = "Jelly Jumbo" }),
				Premium = table.freeze({
					Kind = "Snack",
					Id = "CometCupcake",
					Label = "Comet Cupcake",
				}),
			}),
			table.freeze({
				Free = table.freeze({ Kind = "Coins", Amount = 800, Label = "800 Coins" }),
				Premium = table.freeze({ Kind = "Coins", Amount = 2000, Label = "2,000 Coins" }),
			}),
			table.freeze({
				Free = table.freeze({
					Kind = "Snack",
					Id = "StarSprinkles",
					Label = "Star Sprinkles",
				}),
				Premium = table.freeze({
					Kind = "Snack",
					Id = "StarSprinkles",
					Label = "Star Sprinkles",
				}),
			}),
			table.freeze({
				Free = table.freeze({ Kind = "Coins", Amount = 1500, Label = "1,500 Coins" }),
				Premium = table.freeze({ Kind = "Coins", Amount = 3500, Label = "3,500 Coins" }),
			}),
			table.freeze({
				Free = table.freeze({
					Kind = "Cosmetic",
					Id = "StarBeret",
					Label = "Star Beret Hat",
					FallbackCoins = 2500,
				}),
				Premium = table.freeze({
					Kind = "Cosmetic",
					Id = "FrostCrown",
					Label = "Frost Crown Hat",
					FallbackCoins = 5000,
				}),
			}),
		}),
	}),

	-- Blob Guide map & wayfinder (issue #297): read-only client UI.
	BlobGuide = table.freeze({
		MaxSize = Vector2.new(440, 460),
		ArriveStuds = 14,
		BeamWidth = 1.1,
		BeamHeight = 2.5,
		BeaconBobStuds = 0.7,
		BeaconBobSeconds = 0.9,
		BeamColor = Color3.fromHex("5CE1FF"), -- cyan, distinct from the gold tutorial pointers
		-- Goal arrow (issue #335, client/GoalArrow.luau): floats ahead of the player.
		ArrowAheadStuds = 7,
		ArrowHeightStuds = 4,
		ArrowBounceStuds = 0.8,
		ArrowBounceSpeed = 6, -- radians per second
		ArrowPickSeconds = 0.5, -- how often the goal is re-picked
	}),

	-- Home map areas (issue #337, docs/design/2026-12-02-home-map-areas.md): small themed
	-- spots between the plot lanes. Server prompt gives the reward; the client builds the look.
	-- Angle = atan2(Z, X) in degrees, Ring = distance from the plaza, Radius = floor size.
	-- PromptOffset is local to the area: -Z faces the plaza, +X is to the right.
	HomeAreas = table.freeze({
		CoinsPerTier = 15,
		MinCoins = 15,
		MaxCoins = 90,
		YumSeconds = 20,
		CooldownSeconds = 300,
		DecorMargin = 8, -- winter decor fill stays this far outside each area
		-- Keep both -Z corners clear: Bubble Lagoon (#332) and its spare twin corner.
		Reserved = table.freeze({
			table.freeze({ Center = Vector3.new(-214, 0, -214), Radius = 80 }),
			table.freeze({ Center = Vector3.new(214, 0, -214), Radius = 80 }),
		}),
		List = table.freeze({
			table.freeze({
				Id = "BounceGarden",
				Shard = true, -- one of the four Gloopstar hub areas (fingerposts, shards)
				Name = "Bounce Garden",
				Icon = "🍄",
				Blurb = "Jelly mushrooms",
				Action = "Smell the flowers",
				Reward = "Coins",
				Angle = 112.5,
				Ring = 92,
				Radius = 16,
				PromptOffset = Vector3.new(0, 0, 0),
			}),
			table.freeze({
				Id = "BlobNursery",
				Shard = true, -- one of the four Gloopstar hub areas (fingerposts, shards)
				Name = "Blob Nursery",
				Icon = "🍼",
				Blurb = "Baby blobs nap here",
				Action = "Tuck in a baby",
				Reward = "Coins",
				Angle = 247.5,
				Ring = 92,
				Radius = 16,
				PromptOffset = Vector3.new(0, 0, 1),
			}),
			table.freeze({
				Id = "GooFountain",
				Shard = true, -- one of the four Gloopstar hub areas (fingerposts, shards)
				Name = "Goo Fountain",
				Icon = "⛲",
				Blurb = "Make a wish",
				Action = "Make a wish",
				Reward = "Coins",
				Angle = 157.5,
				Ring = 100,
				Radius = 16,
				PromptOffset = Vector3.new(0, 0, -6),
			}),
			table.freeze({
				Id = "SlimeLab",
				Shard = true, -- one of the four Gloopstar hub areas (fingerposts, shards)
				Name = "Slime Lab",
				Icon = "🧪",
				Blurb = "Brew new goo flavours",
				Action = "Mix a potion",
				Reward = "Yum",
				Angle = 112.5,
				Ring = 160,
				Radius = 18,
				PromptOffset = Vector3.new(0, 0, 2),
			}),
		}),
	}),

	-- Map regions (issue #365, MapRegions.client.luau): the map reads as five big areas. Blob Plaza is
	-- the center (the Great Gloop is its landmark); each quadrant gets a tinted ground patch and one
	-- big landmark in a free gap between plot lanes. Angle/Ring place the landmark like HomeAreas,
	-- Radius is its footprint (MapRegions.spec keeps it clear), TintAngle points at the patch center.
	MapRegions = table.freeze({
		Banner = table.freeze({
			Poll = 0.25,
			Debounce = 0.5,
			Cooldown = 600, -- seconds before the same area's banner may show again
			Enter = 0.3,
			Hold = 2.5,
			Exit = 0.2,
			ChimeVolume = 0.35,
		}),
		TintRing = 200, -- patch center distance from the plaza
		TintRadius = 115, -- patch size: clear of the plaza, the map edge and the next patch
		DecorMargin = 6, -- the winter decor fill stays this far outside each landmark
		-- Area name signs: a floating label over each landmark (and high over the Gloop for the plaza).
		LabelHeight = 50, -- studs above the ground, over a corner landmark
		PlazaLabelHeight = 100, -- high over the Great Gloop so it reads from far away
		LabelSize = Vector2.new(34, 8), -- studs wide and tall
		LabelMaxDistance = 900, -- whole-map distance, so the overhead view shows all five
		-- Light winter touches (snow caps, a few lights, small snowy patches and the Blobmas prop
		-- fill) show until this Pacific time, then the map is plain green. 27 Dec 00:00 = Dec 26 included.
		WinterUntil = table.freeze({ Year = 2026, Month = 12, Day = 27, Hour = 0, Minute = 0 }),
		WinterCapSize = 8, -- snow cap width on top of each landmark
		WinterBulbs = 8, -- string-light bulbs around each landmark
		WinterPatches = 3, -- small snowy patches on each area's ground
		WinterPatchSize = 18, -- snowy patch width in studs
		List = table.freeze({
			table.freeze({
				Id = "BlobPlaza",
				Name = "Blob Plaza",
				Tagline = "Home of the Great Gloop",
				Icon = "🫧",
				Angle = 0,
				Ring = 0, -- the center: no patch, no new landmark
				Radius = 0,
				TintAngle = 0,
				Ground = Color3.fromRGB(122, 219, 102),
				Material = Enum.Material.Grass,
			}),
			table.freeze({
				Id = "SunnyHills",
				Name = "Sunny Hills",
				Tagline = "Catch a breeze by the windmill",
				Icon = "☀️",
				Angle = 67.5,
				Ring = 125,
				Radius = 16,
				TintAngle = 45,
				Ground = Color3.fromRGB(176, 216, 92),
				Material = Enum.Material.Grass,
			}),
			table.freeze({
				Id = "FlowerValley",
				Name = "Flower Valley",
				Tagline = "Find the giant sunflower",
				Icon = "🌷",
				Angle = 157.5,
				Ring = 140,
				Radius = 16,
				TintAngle = 135,
				Ground = Color3.fromRGB(150, 226, 140),
				Material = Enum.Material.Grass,
			}),
			table.freeze({
				Id = "BubbleLake",
				Name = "Bubble Lake",
				Tagline = "Follow the lily pads",
				Icon = "💧",
				Angle = 202.5,
				Ring = 140,
				Radius = 20,
				TintAngle = 225,
				Ground = Color3.fromRGB(98, 204, 150),
				Material = Enum.Material.Grass,
			}),
			table.freeze({
				Id = "WhisperWoods",
				Name = "Whisper Woods",
				Tagline = "Make a wish beneath the trees",
				Icon = "🌳",
				Angle = 337.5,
				Ring = 135,
				Radius = 18,
				TintAngle = 315,
				Ground = Color3.fromRGB(78, 168, 84),
				Material = Enum.Material.LeafyGrass,
			}),
		}),
	}),

	SnackPiles = table.freeze({
		Reach = 19,
		Tick = 0.25,
		Respawn = 18,
		DecorClear = 12,
		AttackRadius = 3,
		-- Each hit makes the pile jump, and it shrinks as it is eaten (SnackPiles.client.luau).
		LayerHeight = 1.3, -- each of the pile's three layers
		PunchSeconds = 0.18,
		PunchScale = 0.1,
		EmptyScale = 0.55, -- size just before it breaks
		CrumbCount = 26,
		AttackOffsetY = 0.5,
		AttackHopSpeed = 7, -- radians per second
		AttackHopHeight = 0.5,
		Areas = table.freeze({
			BlobPlaza = {
				Name = "Candy Crate",
				Color = Color3.fromRGB(249, 109, 128),
				Shape = Enum.PartType.Block,
				Power = 0,
				HP = 28,
				Coins = 16,
				Food = 0.035,
				Spots = { Vector3.new(-24, 0, 51), Vector3.new(24, 0, -51) },
			},
			SunnyHills = {
				Name = "Cookie Stack",
				Color = Color3.fromRGB(222, 153, 88),
				Shape = Enum.PartType.Cylinder,
				Power = 0,
				HP = 55,
				Coins = 28,
				Food = 0.045,
				Spots = { Vector3.new(70, 0, 140), Vector3.new(70, 0, 90) },
			},
			FlowerValley = {
				Name = "Berry Jelly",
				Color = Color3.fromRGB(232, 112, 212),
				Shape = Enum.PartType.Ball,
				Power = 16,
				HP = 100,
				Coins = 45,
				Food = 0.055,
				Spots = { Vector3.new(-160, 0, 40), Vector3.new(-150, 0, 80) },
			},
			BubbleLake = {
				Name = "Bubble Jelly",
				Color = Color3.fromRGB(63, 184, 236),
				Shape = Enum.PartType.Ball,
				Power = 30,
				HP = 180,
				Coins = 72,
				Food = 0.075,
				Spots = { Vector3.new(-140, 0, -90), Vector3.new(-160, 0, -30) },
			},
			WhisperWoods = {
				Name = "Forest Cookie Stack",
				Color = Color3.fromRGB(156, 100, 221),
				Shape = Enum.PartType.Cylinder,
				Power = 52,
				HP = 300,
				Coins = 115,
				Food = 0.095,
				Spots = { Vector3.new(90, 0, -50), Vector3.new(160, 0, -50) },
			},
		}),
	}),

	-- Map structures (issue #394, MapStructures.client.luau): client-only stone and brass detail
	-- around the live map parts. Nothing here moves a tagged part; MapStructuresLayout.spec keeps it clear.
	MapStructures = table.freeze({
		Spokes = 8, -- the plot lanes (Map.Paths), every 45 degrees from +X
		SpokeHalfWidth = 7, -- Map.Paths are 14 wide
		CurbOffset = 7.4, -- curb center from the spoke centerline
		ArchRing = 100, -- spoke gate distance from the center; at r 80 the posts would hit Squish Park
		ArchHalfWidth = 10.5, -- post offset from the centerline; the winter candy-cane lamps sit at 8.5
		ArchHeight = 12,
		ArchDecorClear = 8, -- winter prop footprint plus gate-post radius
		PlotDecorClear = 38, -- includes the outer pergola posts and prop footprint
		RuneRingRadius = 32, -- gold inlay band on the plaza floor (r 36), just inside the leaderboards
		-- Plot compounds: kept out of the drop apron (DropMath: up to ApronOuter from BlobAnchor,
		-- +-ApronHalfAngle around the outward direction), where off-pad drops sit on the ground.
		PergolaCorner = 21.5, -- inner pergola posts, studs from BlobAnchor along and across the plot
		PergolaHeight = 8,
		PopPipeSide = 4, -- brass pressure pipes either side of the POP button
		SpawnPropsBehind = 8, -- spawn crates and lantern sit this far behind PlotSpawn (outward)
		SpawnCrateSide = 4.5,
		-- Cliff rim: terraced cliffs meet the edge of the 560-stud ground,
		-- inside the r 420 winter mountains, so the horizon has depth all year.
		RimInner = 279.9, -- just inside the 280-stud ground edge
		RimSpan = 330, -- cliffs run this far either side along each edge (covers the corners)
		RimCliffsPerSide = 8,
		RimHeightMin = 30, -- cliff top above the ground (y 0); winter drifts reach 22
		RimHeightMax = 52,
		RimDepth = 44,
		RimBaseY = -20, -- below the ground so no gap shows under the cliffs
		RimFallEvery = 3, -- every 3rd cliff pours a goo waterfall
		RimSeed = 3940,
		-- District squares: a cobble square and lantern posts around each MapRegions landmark, kept
		-- inside its DecorMargin so the winter decor fill already leaves the spot clear.
		DistrictCurbWidth = 0.8,
		DistrictPaveMargin = 3.5, -- cobble square radius past the landmark Radius (Goo Fountain is 40 from Flower Valley)
		DistrictPostMargin = 4, -- lantern posts sit this far past the landmark Radius
		DistrictPosts = 4,
		DistrictPostHeight = 7,
	}),

	-- Blobmas: cosmetic winter decor built on each client (ChristmasDecor.client.luau).
	-- Set Christmas = false after the holidays to bring back the green map.
	Season = {
		Christmas = true,
		Advent = table.freeze({
			DoorCoins = table.freeze({
				100,
				150,
				200,
				250,
				300,
				350,
				400,
				450,
				500,
				550,
				600,
				650,
				700,
				750,
				800,
				850,
				900,
				950,
				1000,
				1100,
				1200,
				1300,
				1400,
				1500,
			}),
			DoorCosmetics = table.freeze({
				[7] = "SnowflakeBeanie",
				[14] = "GlitterBow",
				[24] = "StarryTiara",
			}),
			GiftCoins = 5000,
			ClaimsPerSecond = 1,
			RefreshSeconds = 1,
			ToastSeconds = 4,
		}),
		-- One prop per free grid cell fills the empty grass. Raise to cut the part count (~3.9k at 24).
		-- 34 (was 28): about a third fewer props, so the blob stays the hero (simple-bold look).
		DecorCellSize = 48, -- wider cells = fewer winter props (light touches, issue #365)
		PlotLightSpacing = 7, -- studs between string-light bulbs on plot borders (was 3.5)
		DecorSeed = 1225,
		Village = {
			Center = Vector3.new(208, 0, 86),
			Radius = 45,
			Seed = 2512,
			SkipMargin = 8,
			-- Server-wide Light the Tree goal (issue #134).
			Tree = {
				TreeTarget = 48,
				-- Each extra player on the server scales the meter target (see VillageTreeMath).
				TargetPlayerFactor = function(players: number): number
					return 1 + 0.35 * (players - 1)
				end,
				TargetMin = 32,
				TargetMax = 240,
				BoostMultiplier = 2,
				BoostSeconds = 45,
				CooldownSeconds = 12,
				-- One Vector3 attribute (progress, target, lit count) so each publish is a single write.
				StateAttribute = "VillageTreeState",
				AttributePublishSeconds = 0.5,
			},
			-- Village life dynamics (issue #132, VillageLife.luau).
			SleepDistance = 220,
			TwinkleSpeed = 3.2,
			TwinkleSpacing = 14,
			SmokeRateMin = 1.5,
			SmokeRateMax = 7,
			SmokePulseSpeed = 1.8,
			FireWarmRadius = 14,
			FireWarmStrength = 0.22,
			FireCrackleVolume = 0.45,
			PondFriction = 0.02,
			PondFrictionWeight = 100,
			PondOffset = Vector3.new(18, 0, -14), -- frozen pond offset from Center (matches ChristmasVillage)
			PondRadius = 5.5, -- frozen pond ice radius (11-stud diameter in ChristmasVillage)
			VillagerWalkSpeed = 2.8,
			VillagerSkatePeriod = 28,
			VillagerSkateRadius = 4.2,
			StallPromptDistance = 8,
			StallPromptHeight = 3,
			StallFeedbackInterval = 1,
			CocoaYumSeconds = 20,
			CocoaCooldownSeconds = 300,
			CookieCooldownSeconds = 600,
			CookieCoinsPerTier = 20,
			CookieMinCoins = 20,
			CookieMaxCoins = 120,
		},
		-- Wish lantern dock (issue #216, WishDock.luau / WishLanterns.luau): a basket on one lake
		-- dock. Pick a color, a paper lantern floats up across the village for everyone.
		WishDock = table.freeze({
			Colors = table.freeze({
				table.freeze({ Name = "Gold", Color = Color3.fromRGB(255, 185, 85) }),
				table.freeze({ Name = "Rose", Color = Color3.fromRGB(245, 120, 150) }),
				table.freeze({ Name = "Mint", Color = Color3.fromRGB(130, 225, 180) }),
				table.freeze({ Name = "Sky", Color = Color3.fromRGB(120, 190, 255) }),
			}),
			-- The lake dock that holds the basket (WinterScenes builds both lake docks from these).
			DockAngle = 140, -- degrees around the lake, atan2(Z, X)
			DockLength = 12,
			ShoreGap = 3, -- the dock starts this far past the lake radius
			BasketX = -1, -- sideways on the 4-wide deck
			BasketInset = 2, -- from the dock's lake end
			DeckTop = 1.08,
			BasketHeight = 2.8, -- lanterns lift off from this high above the deck
			PromptDistance = 10,
			ReachDistance = 16, -- the server's own check; a bit looser than the prompt for lag
			CooldownSeconds = 20, -- per player
			LiveCap = 12, -- server-wide; the oldest floats away early when it is full
			PickSeconds = 6, -- the color picker closes itself after this long
			-- Flight: every client draws the same path from (start time, seed).
			MinSeconds = 40,
			MaxSeconds = 60,
			RiseStuds = 80,
			DriftStuds = 150,
			AimAt = Vector3.new(0, 0, 0), -- drifts toward the plaza, over the village
			HeadingSpreadDeg = 35,
			LiftSeconds = 4, -- sway and bob ease in over this long
			SwayStuds = 3,
			SwayRate = 0.9,
			BobStuds = 0.6,
			BobRate = 1.7,
			RollDeg = 8,
			FadeSeconds = 6,
			LanternSize = Vector3.new(1.6, 2.2, 1.6),
			LightRange = 14,
			LightBrightness = 1.4,
		}),
		-- Village treats (issue #230, Treats.luau / TreatsFx.client.luau): free cosmetic Tools from
		-- the shop counters. No boosts, coins or saves. Offsets are room coordinates in the
		-- building (x right, y up from the ground-snapped base, z toward the back wall), matching
		-- VillageHomes.build's at(x, y, z); y already includes the floor height.
		Treats = table.freeze({
			Tag = "VillageTreat", -- on every treat Tool, so the client finds them
			PromptDistance = 7,
			ReachSlack = 3, -- the server's own check is a little looser than the prompt for lag
			CooldownSeconds = 5, -- per player per treat
			AlreadyHaveText = "You already have one",
			AlreadyHaveKind = "Notice", -- DropReward kind: floating text with a soft click
			-- Client sip/bite: the Tool's Grip tips back toward the face, holds, then returns.
			ActivateCooldown = 1.4,
			SipSeconds = 0.35,
			HoldSeconds = 0.3,
			SipTiltDeg = 55,
			-- Particles: Lifetime and Speed are shared; each treat sets its own Fx* values.
			ParticleLifetime = NumberRange.new(0.6, 1.1),
			ParticleSpeed = NumberRange.new(2, 5),
			ParticleSize = 0.35,
			IdleSteamRate = 3,
			HandleSize = 0.5, -- the invisible Handle every treat is welded to
			Items = table.freeze({
				table.freeze({
					Id = "Cocoa",
					Name = "Hot cocoa",
					Shop = "Coffee",
					Offset = Vector3.new(-3.5, 5.7, 4.5), -- the espresso machine
					Sound = "Boing",
					Pitch = 1.5,
					FxColor = Color3.fromRGB(245, 248, 255),
					FxCount = 10,
					FxRise = 4,
					FxY = 1.1,
				}),
				table.freeze({
					Id = "Cookie",
					Name = "Cookie",
					Shop = "Coffee",
					Offset = Vector3.new(3.5, 5.4, 4.5), -- the glass dome
					Sound = "Chomp",
					Pitch = 1.6,
					FxColor = Color3.fromRGB(190, 130, 75),
					FxCount = 8,
					FxRise = -18,
					FxY = 0.3,
				}),
				table.freeze({
					Id = "Gingerbread",
					Name = "Gingerbread man",
					Shop = "Bakery",
					Offset = Vector3.new(7, 3.25, 6.2), -- the oven
					Sound = "Chomp",
					Pitch = 1.9,
					FxColor = Color3.fromRGB(205, 130, 70),
					FxCount = 8,
					FxRise = -18,
					FxY = 1.2,
				}),
				table.freeze({
					Id = "CandyCane",
					Name = "Candy cane",
					Shop = "Sweets",
					Offset = Vector3.new(6, 5.5, 4.8), -- the candy dispenser
					Sound = "CoinDing",
					Pitch = 1.7,
					FxColor = Color3.fromRGB(255, 185, 85),
					FxCount = 12,
					FxRise = 1,
					FxY = 1.5,
				}),
			}),
		}),
		-- Snowball piles (issue #222, Snowballs.luau / SnowballThrow.client.luau): make a snowball at a
		-- pile, throw it at anyone. It only puffs; it never hurts, pushes or touches coins or blobs.
		Snowballs = table.freeze({
			-- Plaza (r 52, between the paths), the market street's plaza side, and the village green.
			Piles = table.freeze({
				Vector3.new(59.1, 0, 24.5), -- plaza piles sit at r=64, clear of the r=50 pines and SquishPark
				Vector3.new(-59.1, 0, 24.5),
				Vector3.new(24.5, 0, -59.1),
				Vector3.new(95, 0, -189),
				Vector3.new(66, 0, -202),
				Vector3.new(220, 0, 102),
				Vector3.new(196, 0, 70),
			}),
			ToolName = "Snowball", -- the Tool's name; the client finds it by this
			CountAttribute = "Count",
			Seed = 7222,
			-- Pile look: a lumpy mound of overlapping snow balls with a few sparkles.
			BallsMin = 3,
			BallsMax = 5,
			BallSizeMin = 3.2,
			BallSizeMax = 5.2,
			MoundSpread = 2.4, -- studs the lumps wander from the pile center
			SinkShare = 0.3, -- share of each lump sunk into the ground
			SparkleRate = 3,
			SparkleSeconds = 1.6,
			-- Making a snowball.
			PromptDistance = 8,
			PromptHoldSeconds = 0.3,
			ReachDistance = 12, -- the server's own check; a bit looser than the prompt for lag
			MakeCooldownSeconds = 1,
			PerMake = 2,
			MaxHeld = 10,
			-- Throwing one.
			ThrowsPerSecond = 3, -- RemoteGuard rate; ThrowCooldownSeconds is the real limit
			ThrowCooldownSeconds = 0.5,
			MaxAimDistance = 90, -- aim must be this close to the thrower
			AimMarginStuds = 6, -- the client aims this far inside the limit so lag never fails the check
			HandReach = 8, -- the Tool's handle must be this close to the character's root
			Speed = 60, -- studs per second the lob aims for
			MinFlightSeconds = 0.35,
			MaxFlightSeconds = 2,
			LifetimeSeconds = 4, -- a snowball that hits nothing bursts after this long
			StraySweepSeconds = 1.5, -- Debris sweeps a ball this long after its lifetime, if it somehow stays
			BallSize = 1.1,
			PerPlayerCap = 4, -- flying snowballs per player
			TotalCap = 40, -- flying snowballs on the server
			DecorSkipRadius = 14, -- the Christmas decor fill keeps this far from a pile
			-- The white puff each client draws where a snowball lands or hits someone.
			PuffCount = 14,
			PuffPool = 6, -- puffs that can show at once, so same-frame hits don't share one
			PuffCullDistance = 200, -- studs from the camera; farther hits show no puff
			PuffSeconds = 0.8, -- how long each puff particle lives
			PuffSize = 1.6,
			PuffSpeed = 6,
			ThrowSoundSpeed = 1.35, -- Throw sound pitch for a snowball (the food throw uses 1)
		}),
		-- Winter sky (issue #178, WinterSky.luau): five moods synced on server time for every player (issue #206).
		Sky = table.freeze({
			UpdateSeconds = 0.1,
			HoldSeconds = 60, -- each mood holds this long, then crossfades into the next
			BlendSeconds = 25,
			-- Warm sun tint on lit sides (Lighting.ColorShift_Top; black = none). Fades out as Brightness drops to night.
			SunTint = Color3.fromRGB(48, 32, 12),
			SunTintBrightness = NumberRange.new(1.2, 2.4), -- full night .. full day
			Moods = table.freeze({
				table.freeze({
					Name = "Crisp Alpine Daylight",
					ClockTime = 14.5, -- hours; a mood below the one before it blends forward through midnight
					Brightness = 2.4,
					-- Cool winter blue-white fill so daylight reads snowy, not lavender.
					Ambient = Color3.fromRGB(130, 144, 162),
					OutdoorAmbient = Color3.fromRGB(152, 168, 190),
					Atmosphere = table.freeze({
						Density = 0.16,
						Haze = 0.6,
						Color = Color3.fromRGB(210, 230, 250),
						Decay = Color3.fromRGB(92, 136, 188),
					}),
					BloomIntensity = 0.5,
					BloomThreshold = 0.95,
					ColorCorrection = table.freeze({
						TintColor = Color3.fromRGB(246, 250, 255),
						Saturation = 0.28,
						Contrast = 0.1,
					}),
					SunRaysIntensity = 0.05,
					AuroraGlow = 0,
					SnowPerSecond = 5,
					WindVolume = 0.25, -- not read yet; the indoor/outdoor audio PR plays wind with it
				}),
				table.freeze({
					Name = "Cozy Golden Dusk",
					ClockTime = 17.6,
					Brightness = 1.8,
					-- Lilac-pink fill, not brown, so the snow stays white-gold in the dusk light.
					Ambient = Color3.fromRGB(150, 128, 140),
					OutdoorAmbient = Color3.fromRGB(185, 155, 165),
					Atmosphere = table.freeze({
						Density = 0.2,
						Haze = 0.9,
						Color = Color3.fromRGB(255, 185, 85),
						Decay = Color3.fromRGB(215, 130, 140),
					}),
					BloomIntensity = 0.75,
					BloomThreshold = 0.95,
					ColorCorrection = table.freeze({
						TintColor = Color3.fromRGB(255, 232, 220),
						Saturation = 0.32,
						Contrast = 0.1,
					}),
					SunRaysIntensity = 0.35,
					AuroraGlow = 0,
					SnowPerSecond = 8,
					WindVolume = 0.35,
				}),
				table.freeze({
					Name = "Aurora Borealis Night",
					ClockTime = 21,
					Brightness = 1.6,
					-- Bright enough that the blob keeps its candy colour at night.
					Ambient = Color3.fromRGB(75, 85, 130),
					OutdoorAmbient = Color3.fromRGB(120, 130, 185),
					Atmosphere = table.freeze({
						Density = 0.2,
						Haze = 0.7,
						Color = Color3.fromRGB(110, 160, 220),
						Decay = Color3.fromRGB(22, 46, 92),
					}),
					BloomIntensity = 0.85,
					BloomThreshold = 0.95,
					ColorCorrection = table.freeze({
						TintColor = Color3.fromRGB(225, 230, 255),
						Saturation = 0.22,
						Contrast = 0.15,
					}),
					SunRaysIntensity = 0,
					AuroraGlow = 1.25,
					SnowPerSecond = 6,
					WindVolume = 0.3,
				}),
				table.freeze({
					Name = "Cozy Blizzard", -- toned down to a light flurry so players can see (#334)
					ClockTime = 23,
					Brightness = 1.2,
					Ambient = Color3.fromRGB(110, 120, 140),
					OutdoorAmbient = Color3.fromRGB(150, 160, 180),
					Atmosphere = table.freeze({
						Density = 0.24,
						Haze = 1.2,
						Color = Color3.fromRGB(220, 228, 240),
						Decay = Color3.fromRGB(150, 160, 180),
					}),
					BloomIntensity = 0.7,
					BloomThreshold = 0.95,
					ColorCorrection = table.freeze({
						TintColor = Color3.fromRGB(225, 232, 245),
						Saturation = 0.1,
						Contrast = 0,
					}),
					SunRaysIntensity = 0,
					AuroraGlow = 0,
					SnowPerSecond = 30,
					WindVolume = 1,
				}),
				table.freeze({
					Name = "Starlit Silent Night",
					ClockTime = 3,
					Brightness = 1.5,
					Ambient = Color3.fromRGB(70, 80, 125),
					OutdoorAmbient = Color3.fromRGB(115, 125, 180),
					Atmosphere = table.freeze({
						Density = 0.12,
						Haze = 0.3,
						Color = Color3.fromRGB(100, 150, 215),
						Decay = Color3.fromRGB(20, 42, 88),
					}),
					BloomIntensity = 0.75,
					BloomThreshold = 0.95,
					ColorCorrection = table.freeze({
						TintColor = Color3.fromRGB(220, 228, 255),
						Saturation = 0.18,
						Contrast = 0.2,
					}),
					SunRaysIntensity = 0,
					AuroraGlow = 0.55,
					SnowPerSecond = 0,
					WindVolume = 0.05,
				}),
			}),
			-- Tints any place-file Terrain.Clouds so the sky never reads purple (issue #263).
			CloudColor = Color3.fromRGB(232, 240, 252),
			-- Lower snowy alpine ridge (4 tiers, issue #263) so more winter sky and aurora show.
			MountainRadius = 420,
			MountainCount = 26,
			MountainTiers = 4,
			MountainHeightMin = 34,
			MountainHeightMax = 64,
			MountainOuterScale = 1.2,
			-- Rolling snowbanks + perimeter pine ring hiding the invisible edge wall (issue #263).
			Edge = table.freeze({
				DriftCount = 5,
				DriftSpan = 250,
				DriftLengthMin = 155,
				DriftLengthMax = 185,
				DriftHeightMin = 14,
				DriftHeightMax = 22,
				DriftDepthMin = 34,
				DriftDepthMax = 44,
				DriftOffset = 14,
				PineCount = 7,
				PineSpan = 255,
				PineOffsetMin = 14,
				PineOffsetMax = 28,
				PineScaleMin = 2.6,
				PineScaleMax = 3.8,
			}),
			-- Night aurora ribbons (issue #262): brighter, wider and less see-through.
			Aurora = table.freeze({
				CenterTransparency = 0.38,
				EdgeTransparency = 0.52,
				BrightnessScale = 2.6,
				Width0Base = 85,
				Width0Step = 16,
				Width1Base = 115,
				Width1Step = -10,
				CurveAmplitude = 120,
				TextureSpeedBase = 0.03,
				TextureSpeedStep = 0.01,
			}),
			Seed = 1912,
		}),
		-- Winter scenes (issue #178 part 2, WinterScenes.luau): free grass between plot lanes.
		-- SkipRadius keeps the decor fill off each scene; the market tree reaches ~63 studs out.
		Scenes = table.freeze({
			Lake = table.freeze({
				Center = Vector3.new(-214, 0, -88),
				Radius = 26,
				LobeOffset = Vector3.new(0.55, 0, 0.35), -- second ice lobe offset in multiples of Radius (matches WinterScenes)
				LobeRadiusScale = 0.6, -- second ice lobe radius as a share of Radius (width 1.2r in WinterScenes)
				SkipRadius = 50,
				Seed = 3110,
			}),
			Market = table.freeze({
				Center = Vector3.new(88, 0, -214),
				Length = 84,
				Houses = 5,
				Stalls = 4,
				SkipRadius = 72,
				Seed = 4120,
			}),
			-- Walk-in village (VillageHomes.luau): a shop and a home in each free gap between
			-- plot lanes (the other gaps hold the Blobmas Village, the lake and the market).
			Homes = table.freeze({
				Ring = 205, -- distance from the map center
				Pair = 17, -- sideways offset of the shop (+) and the home (-)
				GapAngles = { 67.5, 112.5, 157.5, 247.5, 337.5 }, -- degrees, atan2(Z, X)
				Shops = { "Coffee", "Bakery", "Toys", "Books", "Sweets" },
				SkipRadius = 22, -- decor fill stays this far from each building center
				Seed = 5150,
				RayStartY = 100, -- studs above y = 0 where ground-snap rays start
				SkirtEpsilon = 0.05, -- ground spread below this adds no foundation skirt
			}),
		}),
		-- Indoor/outdoor sound (issue #209, IndoorAmbience.client.luau). Wind follows the sky mood's
		-- WindVolume outdoors; inside a building it is muffled and the room loop fades in.
		Ambience = table.freeze({
			SoundIds = table.freeze({
				Wind = 9113286969, -- Barstow Wind Light Blustery Low Howl 2, looped
				ShopBell = 9125935023, -- Shop Door Bell Ceramic Mug Cowbell Hits Ring
				CafeRoom = 9119445699, -- Spago Main Dining Room 1, looped
				Fireplace = 9112780193, -- Fireplace Constant Burning Flame 1 (SFX), looped; also the village fire pit
			}),
			WindMaxVolume = 0.5, -- wind volume when the mood's WindVolume is 1
			WindIndoorShare = 0.2, -- share of the wind still heard indoors
			MuffleMidGain = -12, -- dB; the equalizer sits at 0 outdoors
			MuffleHighGain = -40,
			FireVolume = 0.45,
			CafeVolume = 0.35,
			BellVolume = 0.6,
			FadeSeconds = 0.8, -- time to go fully indoors or outdoors
			CheckHz = 8, -- how often the player's position is checked
		}),
		-- Village magic (issue #214, FloatingMagic.luau): cosmetic floating lights, all client side.
		Magic = table.freeze({
			Seed = 6214,
			CullDistance = 260, -- studs from the camera; farther items are hidden and not animated
			-- How dark each Sky mood counts (0 bright day .. 1 deepest night), by mood Name.
			MoodDarkness = table.freeze({
				["Crisp Alpine Daylight"] = 0.1,
				["Cozy Golden Dusk"] = 0.5,
				["Aurora Borealis Night"] = 0.85,
				["Cozy Blizzard"] = 0.6,
				["Starlit Silent Night"] = 1,
			}),
			-- Paper sky lanterns that rise over the lake and the village, then fade and recycle.
			Lanterns = table.freeze({
				Max = 24, -- pool size; the count shown follows the sky's darkness
				MinShare = 0, -- share of the pool still lit in full daylight (0: clean day sky)
				SpawnRadius = 60, -- studs around the lake and the village center
				StartHeight = 10,
				EndHeight = 120,
				RiseSeconds = 45, -- one trip from start to end height
				FadeShare = 0.12, -- share of the trip spent fading in, and again fading out
				Size = Vector3.new(2.4, 3.2, 2.4),
				Frame = 0.3, -- thickness of the wood posts and plates
				GlowTransparency = 0.15,
				SwayStuds = 4,
				SwayHz = 0.07,
				SwayHzZ = 0.05,
				BobStuds = 0.6,
				BobHz = 0.4,
				LightRange = 16,
				LightBrightness = 1.4,
			}),
			-- Glowing motes with trails that circle the candy-cane lamps near the camera and
			-- keep the player company outdoors.
			Wisps = table.freeze({
				Cap = 24, -- lamp wisps plus companions
				Companions = 0, -- 0: no glowing motes crowding the player and the blob
				Range = 80, -- studs from the camera; lamps this near get a wisp
				RefreshSeconds = 0.5,
				Size = 0.7,
				TrailWidth = 0.35,
				TrailSeconds = 0.65,
				TrailDelay = 0.15, -- a wisp moved to a new lamp waits this long to restart its trail
				OrbitRadius = 3.5,
				OrbitSpeed = 1.1, -- radians per second
				BobStuds = 1,
				BobHz = 0.3,
				CompanionRadius = 6,
				CompanionHeight = 4,
				CompanionSpeed = 0.5,
			}),
			-- Flat six-armed ice crystals turning slowly high above the plaza and the lake.
			-- Spots is empty (issue #281): the giant sky snowflakes were big, noisy and read as UI.
			-- Add a spot back to bring one back.
			Snowflakes = table.freeze({
				Spots = table.freeze({} :: { Vector3 }),
				ArmLength = 34, -- studs from the center to an arm tip
				ArmWidth = 3,
				Thickness = 0.5,
				BranchShare = 0.35, -- branch length as a share of the arm length
				BranchAt = 0.55, -- how far out along the arm the branches start (share of arm)
				BranchWidthShare = 0.7,
				Transparency = 0.35,
				SpinSeconds = 60,
				BobStuds = 5,
				DriftStuds = 10,
				DriftHz = 0.03,
				TiltRadians = 0.18,
			}),
			-- Ivory candles hanging near the ceiling inside the shops. Spots are room
			-- coordinates (x, z) from the building center; the door is at -Z.
			Candles = table.freeze({
				Rooms = table.freeze({
					table.freeze({
						Kind = "Coffee",
						Spots = table.freeze({ Vector2.new(-6.5, -1.7), Vector2.new(6.5, -1.7) }),
					}),
					table.freeze({
						Kind = "Books",
						Spots = table.freeze({ Vector2.new(-5, -3), Vector2.new(5, -3) }),
					}),
				}),
				Height = 9, -- cluster height above the building base; the floor is 1, the ceiling 12
				HeightJitter = 0.6,
				PerClusterMin = 3,
				PerClusterMax = 5,
				Spread = 1.3,
				WaxHeight = 1.1,
				WaxWidth = 0.45,
				FlameSize = 0.4,
				BobStuds = 0.35,
				BobHz = 0.35,
				LightRange = 9,
				LightBrightness = 0.7,
			}),
		}),
		-- Snow footprints and frosty breath puffs (issue #223, SnowTrails.luau). Cosmetic only.
		Footprints = table.freeze({
			UpdateHz = 15, -- throttled Heartbeat update rate
			CullDistance = 120, -- studs from the camera; farther characters are skipped
			PoolCap = 120, -- fixed print pool; oldest print is reused first
			StrideStuds = 2.6, -- horizontal travel before stamping the next print
			MinMoveStuds = 0.05, -- minimum horizontal root displacement per tick to count as walking
			SideOffset = 0.45, -- left/right half-stance width in studs
			Size = Vector3.new(0.75, 0.08, 1.35), -- thin flat oval (width, thickness, length)
			GroundLift = 0.02, -- lift along ground normal so prints never z-fight
			RayUpOffset = 1, -- downward ray start above HumanoidRootPart
			R6LegStuds = 2, -- R6 legs below the root (R6 HipHeight is 0)
			GroundSlack = 0.75, -- extra downward reach past HipHeight + root half-height for grounded check
			FadeSeconds = 8, -- how long a print takes to fade out completely
			BaseTransparency = 0.25, -- starting transparency of a fresh print
			BreathMinSeconds = 2.8, -- min pause between frosty breath puffs per character
			BreathMaxSeconds = 4.6, -- max pause (random jitter per character)
			BreathCount = 4, -- particles emitted per breath burst
			BreathForward = 0.65, -- studs in front of the Head's face (-Z)
			BreathDown = -0.15, -- vertical offset from Head center toward the mouth
			BreathLifetime = NumberRange.new(0.65, 1.1),
			BreathSpeed = NumberRange.new(0.8, 1.8),
			BreathSpread = Vector2.new(18, 14),
			BreathSizeStart = 0.22,
			BreathSizeEnd = 0.7,
			BreathTransparencyStart = 0.45,
			BreathFadeInShare = 0.15,
			BreathDrag = 3,
			BreathRise = 0.9, -- upward drift acceleration in studs/s^2
			BreathLightEmission = 0.15,
			BreathLightInfluence = 0.6,
			BreathRotSpeed = NumberRange.new(-40, 40),
			BreathRotation = NumberRange.new(0, 360),
			RoofRayStuds = 16, -- upward ray length to detect an overhead roof
		}),
		-- Village interiors (issue #224): swinging doors and hearths (VillageInteriors.luau, client,
		-- cosmetic; doors never collide) and seats (VillageSeats.luau, server, so seating works).
		Interiors = table.freeze({
			CheckHz = 8, -- how often door ranges are checked
			CullDistance = 140, -- studs from the camera; farther hearths stop flickering
			Door = table.freeze({
				OpenRange = 12, -- studs from the door center that swing it open
				CloseRange = 18, -- it swings shut once the player is farther than this
				OpenDegrees = 100, -- outward swing, clear of the furniture and the wall lamps
				TweenSeconds = 0.55,
				Thickness = 0.4,
				Planks = 4,
				KnobSize = 0.5,
				KnobHeight = 3.6, -- above the floor
				BraceInset = 0.6, -- the dark cross boards sit this far from the door top and bottom
				WreathHeight = 5.4,
				WreathSize = 1.7,
			}),
			Seat = table.freeze({
				StoolSize = Vector3.new(1.4, 0.2, 1.4), -- sunk into a stool top
				SofaSize = Vector3.new(2.4, 0.2, 2.4), -- one seat resting on the sofa; 2.4 is its depth
			}),
			Hearth = table.freeze({
				FireSize = 3.2,
				FireHeat = 6,
				EmberRate = 8,
				LightColor = Color3.fromRGB(255, 185, 85),
				LightRange = 16,
				LightBrightness = 1.4,
				FlickerHz = 2.2,
				FlickerAmount = 0.3, -- brightness swings +/- this share
			}),
		}),
		-- Village magic (issue #217, WonderFx.luau + WonderMath.luau): snow-globe orbs,
		-- musical ornaments around the market tree, and a night-only sleigh parade.
		Wonder = table.freeze({
			PentatonicSemitones = table.freeze({ 0, 2, 4, 7, 9 }),
			BellSoundId = 9126073001, -- Config.Sounds.CoinDing
			BellBaseSpeed = 0.58,
			BellVolume = 0.5,
			BellRollOff = NumberRange.new(16, 90),
			MaxChimeVoices = 6,
			OrbCount = 6, -- half over the lake, half over the central plaza ring
			-- Lissajous path frequencies (Hz on x, y, z), cycled across the orbs.
			OrbPathFreqs = table.freeze({
				Vector3.new(0.22, 0.43, 0.31),
				Vector3.new(0.27, 0.37, 0.19),
				Vector3.new(0.18, 0.49, 0.29),
			}),
			OrbPulseClear = 0.35, -- share the glass clears at the peak of a pulse
			OrbRadius = 1.9,
			OrbInnerScale = 0.9,
			OrbGlassTransparency = 0.5,
			OrbShellTransparency = 0.78,
			OrbHeight = NumberRange.new(8, 14),
			OrbLakeRadius = Vector2.new(16, 14),
			OrbPlazaRing = 31,
			OrbPlazaDrift = 6,
			OrbTriggerRange = 10,
			OrbCooldownSeconds = 1.2,
			OrbPulseSeconds = 0.6,
			OrbPulseScale = 0.35,
			OrbSnowRate = 5,
			OrbBurstCount = 18,
			OrbLightBrightness = NumberRange.new(1.2, 3.2), -- idle..pulse
			OrbLightRange = 14,
			OrbStarSpinSpeed = 2.2,
			OrbCullDistance = 220,
			MarketTreeOffset = 12, -- matches WinterScenes bigTree (half + 12 along local +Z)
			OrnamentCount = 12,
			OrnamentRadius = 11.5,
			OrnamentHeight = NumberRange.new(4, 12),
			OrnamentBobAmp = 0.55,
			OrnamentBobSpeed = 1.6,
			OrnamentSpinSpeed = 0.9,
			OrnamentTouchRange = 1.1, -- studs from the avatar's box to an ornament's center (its half-size)
			OrnamentCooldownSeconds = 0.55,
			OrnamentWobbleSeconds = 0.45,
			OrnamentWobbleAngle = 0.45,
			OrnamentBurstCount = 14,
			OrnamentCullDistance = 160,
			ParadeIntervalSeconds = 600,
			ParadeDurationSeconds = 25,
			ParadeTimeOffsetSeconds = 0, -- Studio test knob: shift server time to trigger on demand
			ParadeNightStartHour = 20,
			ParadeNightEndHour = 5,
			ParadeStart = Vector3.new(-290, 68, -170),
			ParadeEnd = Vector3.new(290, 68, 170),
			ParadeArcHeight = 52,
			ParadeReindeerCount = 4,
			ParadeGallopSpeed = 6.5,
			ParadeGallopLift = 0.55,
			ParadeGallopPitch = 0.14, -- radians the reindeer rock while galloping
			ParadeStardustRate = 24,
			ParadeCullDistance = 600,
			SleighBellSoundId = 9119447936, -- Config.Sounds.TreeLit
			SleighBellVolume = 0.8,
			SleighBellSpeed = 1.15,
			SleighBellRollOff = NumberRange.new(80, 420),
		}),
		-- Sky islands, starlight stepping stones and cocoa deck (issue #215, SkyIslands.luau).
		Islands = table.freeze({
			Small = table.freeze({
				table.freeze({ Center = Vector3.new(242, 46, 38), Radius = 9, Seed = 6101 }),
				table.freeze({ Center = Vector3.new(-222, 32, -96), Radius = 9.5, Seed = 6102 }),
				table.freeze({ Center = Vector3.new(-242, 50, -48), Radius = 8.5, Seed = 6103 }),
			}),
			Deck = table.freeze({
				Center = Vector3.new(244, 34, 140),
				Radius = 12.5,
				Seed = 6200,
			}),
			Stones = table.freeze({
				Count = 14,
				StartY = 2,
				Radius = 16.8,
				EndRadius = 15.8,
				StartAngle = math.rad(235), -- faces the Blobmas Village so the first stone invites players up
				Turns = 1.15,
				StoneWidth = 5,
				StoneHeight = 0.7,
				RimBobStuds = 0.3, -- only the non-colliding glow rim bobs; the stone stays put
				RimBobHz = 0.4,
				RimBobPhaseStep = 0.7,
				MaxJumpUp = 6,
				MaxJumpAcross = 10.5,
				ChimeVolume = 0.4,
				ChimeBaseSpeed = 0.55,
				ChimeCooldown = 1.2,
				ChimeVoices = 4,
				PentatonicSteps = table.freeze({ 0, 2, 4, 7, 9 }),
			}),
			RingSpinSpeed = 0.35, -- rad/s for the golden stardust rings
			RingSegments = 6,
			RingDrop = 8.5, -- studs below the island top
			CullDistance = 240, -- studs from camera; farther islands pause bobbing, spin and particles
			SkipRadius = 36, -- spiral base (24) plus a pine canopy's overhang (11), so no tree pokes through
			StardustRate = 8,
			SteamRate = 4,
			BrazierLightRange = 22,
			BrazierLightBrightness = 1.4,
			BrazierFireSize = 2.4,
			BrazierFireHeat = 3,
			GazeboLightRange = 28,
		}),
		-- Village shop props & local interactions (issue #231, VillageShops.luau).
		Shops = table.freeze({
			CullDistance = 120, -- studs from camera; farther shops disable lights, particles & FX
			MaxLights = 4, -- mobile PointLight cap across Coffee, Bakery and Sweets
			CoffeeLanternLightCap = 2,
			LanternLightRange = 10,
			LanternLightBrightness = 0.85,
			DomeLightRange = 11,
			DomeLightBrightness = 1.0,
			JarLightRange = 9,
			JarLightBrightness = 0.8,
			PromptDistance = 8,
			PromptCooldown = 1.2,
			MinPromptSpacing = 3, -- studs from Treats (#230) prompt spots
			RollOff = NumberRange.new(10, 48),
			-- Coffee shop cat (local to building base, Y above floor F)
			CoffeeCatSpot = Vector3.new(-3.0, 0, -1.75),
			CoffeeCatPromptOffset = Vector3.new(0, 1.4, 0),
			CatPurrSoundId = 9119740811, -- Config.Sounds.Throw (softened & slowed into a purr)
			CatPurrSpeed = 0.42,
			CatPurrVolume = 0.35,
			CatBreathSeconds = 1.6,
			CatBreathCycles = 2,
			CatBreathScale = 0.14,
			CatHeartCount = 4,
			CatHeartSeconds = 1.4,
			CatHeartStagger = 0.12,
			CatHeartRise = 2.4,
			CatHeartSpread = 0.9,
			-- Bakery centerpiece, flour dust & brass register
			BakeryDomeSpot = Vector3.new(0, 0, -0.5),
			BakeryPrepSpot = Vector3.new(3.2, 3.7, 4.5),
			BakeryFlourRate = 3,
			BakeryRegisterSpot = Vector3.new(-3.6, 3.7, 4.5),
			BakeryRegisterPromptOffset = Vector3.new(0, 1.0, 0),
			RegisterSoundId = 9126073001, -- Config.Sounds.CoinDing (pitched cha-ching)
			RegisterSpeed = 1.25,
			RegisterVolume = 0.55,
			RegisterSparkleCount = 14,
			RegisterDrawerSeconds = 0.65,
			RegisterDrawerSlide = 0.35,
			-- Sweets candy dispenser wheel & glowing counter jars
			SweetsWheelSpot = Vector3.new(6, 6, 4.8),
			SweetsPromptSpot = Vector3.new(8.2, 5.0, 2.2), -- handle side, >= 3 studs from wheel and candy cane
			WheelSpinSeconds = 1.05,
			WheelSpinTurns = 3,
			WheelClickNotches = 4, -- ratchet clicks per turn
			WheelClickSoundId = 9119717529, -- Config.Sounds.Click
			WheelClickSpeed = NumberRange.new(0.95, 1.25),
			WheelClickVolume = 0.45,
			WheelSparkleCount = 18,
			-- Treats (#230) prompt anchors, converted to Y above floor F (#230 offset Y minus FLOOR 1)
			TreatsSpots = table.freeze({
				Coffee = table.freeze({
					Vector3.new(-3.5, 4.7, 4.5), -- cocoa
					Vector3.new(3.5, 4.4, 4.5), -- cookie
				}),
				Bakery = table.freeze({
					Vector3.new(7, 2.25, 6.2), -- gingerbread (oven)
				}),
				Sweets = table.freeze({
					Vector3.new(6, 4.5, 4.8), -- candy cane
				}),
			}),
		}),
		-- Village shopkeepers (issue #238, VillageShopkeepers.luau): one blocky keeper behind each
		-- shop counter. Client-only and cosmetic. A Looks entry only gets a keeper when its Kind has a
		-- VillageHomesLayout.COUNTERS entry (Books has none yet), so a new shop is one entry here.
		Shopkeepers = table.freeze({
			Behind = 2.4, -- studs from the counter center toward the back wall, in room Z
			MinSpacing = 3, -- studs from every Treats (#230) and shop prop (#231) prompt anchor
			CullDistance = 100, -- studs from camera; farther keepers freeze and hide their bubble
			NearDistance = 16, -- studs from a player inside the shop that count as "came near"
			LeaveDistance = 20, -- must walk this far to reset, so edge-standing does not flicker
			SwayHz = 0.35,
			SwayYawDeg = 4,
			SwayBobStuds = 0.07,
			WaveSeconds = 2.2,
			WaveSwings = 3,
			WaveRaiseDeg = 150, -- arm angle from hanging down; 180 is straight up
			WaveSwingDeg = 18,
			BubbleSeconds = 4.5,
			BubbleCooldown = 8, -- seconds before the same keeper speaks again
			BubbleSize = UDim2.fromOffset(210, 62),
			BubbleLift = 2.3, -- studs above the head
			Looks = table.freeze({
				table.freeze({
					Kind = "Coffee",
					Apron = Color3.fromRGB(125, 85, 55),
					Hat = Color3.fromRGB(235, 60, 75),
					Crown = 0.55, -- hat crown height in studs
					Lines = table.freeze({
						"Fresh cocoa, hot and cozy!",
						"Welcome in! Warm up by the lanterns.",
						"Marshmallows make everything better.",
					}),
				}),
				table.freeze({
					Kind = "Bakery",
					Apron = Color3.fromRGB(255, 165, 190),
					Hat = Color3.fromRGB(250, 252, 255),
					Crown = 1.1,
					Lines = table.freeze({
						"Mmm, the gingerbread is ready!",
						"Come smell the warm cookies!",
						"Careful, the oven is toasty!",
					}),
				}),
				table.freeze({
					Kind = "Sweets",
					Apron = Color3.fromRGB(80, 180, 255),
					Hat = Color3.fromRGB(255, 130, 200),
					Crown = 0.8,
					Lines = table.freeze({
						"Peppermint swirls and gumdrops!",
						"Give the candy wheel a spin!",
						"Sweet to see you today!",
					}),
				}),
				table.freeze({
					Kind = "Toys",
					Apron = Color3.fromRGB(80, 210, 120),
					Hat = Color3.fromRGB(255, 205, 70),
					Crown = 0.7,
					Lines = table.freeze({
						"Peek at the toy train!",
						"Something fun is in every box!",
						"Welcome to the toy workshop!",
					}),
				}),
			}),
		}),
		-- Ice skating on the lake + skate rental shack (issue #221, IceSkating.luau).
		-- Free and client-only: other players do not see your skates.
		Skating = table.freeze({
			-- Shack spot on the shore, clear of the docks (140, 255), bridge (0, 190) and lamps.
			ShackAngle = 235, -- degrees around the lake, atan2(Z, X)
			ShackShoreOffset = 8.5, -- studs past Lake.Radius to the shack center
			PromptDistance = 10,
			RackPairs = 3, -- pairs of chunky skates displayed on the shack shelves
			LanternLightBrightness = 1.6,
			LanternLightRange = 18,
			-- Gliding physics on ice (studs/s and per-second rates).
			MaxSpeed = 26,
			Acceleration = 2.4, -- low rate so momentum builds smoothly and turns carve wide
			Drag = 0.85, -- gentle coasting decay with no movement input
			StopSpeed = 0.08, -- snaps tiny drift to zero
			BlockedRatio = 0.5, -- release glide velocity if real XZ speed drops below this share
			-- Ice effects (sparkle trail + looped glide sound, reusing Config.Sounds.Throw).
			EffectMinSpeed = 2,
			TrailLifetime = 0.55,
			GlideSoundVolume = 0.38,
			GlideSoundPitchMin = 0.65,
			GlideSoundPitchMax = 1.05,
			SoundFadeRate = 8,
		}),
		-- Hillside candy-cane stairs + log lodge (issue #236, HillsideLodge.luau / LodgeGuestbook.luau).
		-- Placed in the far map corner past Plot 2 (~138 studs from the village), clear of Blobmas Village, SkyIslands, VillageHomes and plots.
		Lodge = table.freeze({
			Center = Vector3.new(212, 0, 224),
			FaceAt = Vector3.new(0, 0, 0),
			HillHeight = 8,
			HillRadii = table.freeze({ 21.5, 18.5, 15.5, 12.5 }),
			StairStartZ = -28.5, -- foot of stairs in lodge-base local space (ground level)
			StairEndZ = -12.5, -- top of stairs meeting the summit plateau edge
			StairWidth = 6,
			StepCount = 12,
			SkipHillRadius = 26, -- decor fill stays outside the hillside
			SkipStairHalfX = 8, -- decor fill stays outside the stair corridor
			SkipStairExtraZ = 5, -- extra padding past the foot of the stairs
			PromptDistance = 10,
			-- Piano: short original pentatonic jingle using Config.Sounds.CoinDing pitched by semitone.
			PianoNotes = table.freeze({ 0, 4, 7, 12, 9, 7, 4, 0 }),
			PianoBaseSpeed = 0.55,
			PianoStepSeconds = 0.24,
			PianoVolume = 0.35,
			PianoCooldownSeconds = 3,
			-- Cider pot: purely cosmetic steam + sip emote (no item).
			CiderSteamRate = 5,
			CiderBurstCount = 14,
			CiderEmoteSeconds = 2.2,
			CiderCooldownSeconds = 3,
			-- Hearth flicker (culled by camera distance).
			HearthCullDistance = 140,
			HearthFireSize = 3.2,
			HearthFireHeat = 6,
			HearthEmberRate = 8,
			HearthLightRange = 18,
			HearthLightBrightness = 1.5,
			HearthFlickerHz = 2.2,
			HearthFlickerAmount = 0.25,
			-- Guestbook: server-shared, rate-limited, capped recent preset sticker stamps (no typed text).
			GuestbookReach = 16, -- server distance check; slightly looser than PromptDistance for lag
			StampCooldownSeconds = 15,
			GuestbookCap = 12,
			PickSeconds = 8, -- sticker picker auto-closes after this long
			Stickers = table.freeze({
				table.freeze({
					Name = "Star",
					Icon = "★",
					Color = Color3.fromRGB(255, 210, 75),
				}),
				table.freeze({
					Name = "Snow",
					Icon = "❄",
					Color = Color3.fromRGB(130, 210, 255),
				}),
				table.freeze({
					Name = "Pine",
					Icon = "▲",
					Color = Color3.fromRGB(95, 200, 125),
				}),
				table.freeze({
					Name = "Heart",
					Icon = "♥",
					Color = Color3.fromRGB(245, 110, 140),
				}),
				table.freeze({
					Name = "Cocoa",
					Icon = "♨",
					Color = Color3.fromRGB(220, 155, 95),
				}),
				table.freeze({
					Name = "Sparkle",
					Icon = "✦",
					Color = Color3.fromRGB(200, 150, 255),
				}),
			}),
		}),
		-- Village bell tower (issue #237, BellTower.luau + BellTowerMath.luau): client-only and cosmetic.
		-- The clock hands follow Lighting.ClockTime (WinterSky sets it from server time, so every
		-- player sees the same hands) and the bell rings the hour as 12-hour chimes.
		BellTower = table.freeze({
			-- Between the plot lanes at 0 and 45 degrees, ~62 studs from the village center (208, 86)
			-- and 12 studs off the plaza-to-village line so it doesn't hide the welcome arch.
			-- Clear of the plaza, the snowball pile at (196, 70) and the sky deck.
			Center = Vector3.new(147, 0, 74),
			SkipRadius = 18, -- decor fill stays this far from the tower center
			CullDistance = 260, -- studs from the camera; farther the tower stops animating and ringing
			HandHz = 20, -- clock hand updates per second
			ChimeInterval = 0.6, -- seconds between chimes of one hour
			RingGapSeconds = 60, -- at most one chime sequence per minute (sky blends sweep hours fast)
			ChimeVoices = 3, -- sound pool, so a chime never cuts off the one before it
			BellSoundId = 9126073001, -- Config.Sounds.CoinDing, slowed down to a deep bell tone
			BellVolume = 0.55,
			BellBaseSpeed = 0.5,
			BellRollOff = NumberRange.new(24, 120),
			SwayDegrees = 16, -- first swing of the bell after a chime
			SwayHz = 1.7,
			SwaySettleSeconds = 1.1, -- the swing fades to about a third in this long
			SnowPuffCount = 14, -- snow shaken off the roof per chime
		}),
		-- Toy workshop + bookshop interiors (issue #235, ToyBook.luau). Client-only and cosmetic:
		-- nothing here grants items or currency. Spots are room X, Z (floor at Y = 0 above F).
		ToyBook = table.freeze({
			Seed = 235,
			CullDistance = 120, -- studs from the camera; farther rooms stop animating and lights go off
			CheckSeconds = 0.25, -- how often the camera distance is checked
			MaxLights = 2, -- PointLights across all rooms' props (the nook lamp and the alcove)
			LightRange = 13,
			LightBrightness = 1,
			PromptDistance = 7,
			PromptCooldown = 1,
			-- Toys: a little train on a floor track by the left window, a jack-in-the-box.
			TrainCenter = Vector2.new(-5.8, 1.5),
			TrainRadius = 1.8,
			TrainLapSeconds = 9,
			TrainCars = 3, -- engine + cars
			TrainSpacing = 0.75, -- radians between cars along the track
			JackSpot = Vector2.new(7.2, -4.2),
			JackSeconds = 2.4,
			JackRamp = 0.15, -- share of the pop spent rising (and again falling)
			JackRise = 2.5, -- studs the head travels
			JackShake = 0.2, -- radians of head wobble
			-- Books: snow globe cabinet, secret bookcase to an alcove, four lore books.
			GlobeSpot = Vector2.new(7.1, 7.5),
			GlobeCount = 4,
			GlobeSeconds = 2,
			GlobeFlakes = 16,
			GlobeShake = 0.14, -- radians
			SecretSeconds = 6, -- the bookcase stays open this long
			SecretRamp = 0.12,
			SecretOpenDegrees = 90,
			Lore = table.freeze({
				table.freeze({
					Title = "The First Blob",
					Text = "Long ago, one tiny blob woke up very hungry. It nibbled an apple, giggled, and grew a little. Then it nibbled a bit more. That is how every giant blob begins!",
				}),
				table.freeze({
					Title = "Why Blobs Wobble",
					Text = "Blobs wobble because they are happy all the way through. A full tummy goes jiggle-jiggle, and a full heart goes wiggle-wiggle. Try it with a friend!",
				}),
				table.freeze({
					Title = "Blobmas Snow",
					Text = "On snowy nights the blobs gather by the lights to share cocoa and cookies. Nobody counts the cookies. The more friends who come, the more cozy it gets.",
				}),
				table.freeze({
					Title = "The Secret Shelf",
					Text = "Psst! You found the hidden nook. Blobs hide their favorite book here, so please keep it a secret. Snuggle in, read a page, and then go share a snack.",
				}),
			}),
		}),
	},
	-- Cosmetic client FX budgets (weather sparkles, camera-followed particles).
	Performance = {
		WeatherParticleRate = 12,
		SnowCameraFollowHz = 20,
		-- New Year fireworks: seconds between shows, bursts per show, and the lowest graphics
		-- quality level (Automatic always counts) that still plays them.
		NewYearBurstSeconds = 30,
		NewYearBurstsPerShow = 3,
		NewYearMinQualityLevel = 3,
	},
	-- Tool tray (issue #233): lets players equip and put away Backpack Tools while
	-- SnackStandUI keeps the Roblox Backpack CoreGui hidden for the snack hotbar.
	ToolTray = table.freeze({
		-- Below the right-edge HUD (music 0, drop odds 1); -1 so a wrapped tray overlapping
		-- them on a small screen always draws underneath and their buttons stay clickable.
		DisplayOrder = -1,
		-- Pixels kept free at the top of the right edge (music button, friends chip).
		TopReserve = 200,
		ButtonWidth = 128,
		ButtonHeight = 46, -- >= 44 px minimum touch target for phones
		ButtonGap = 5,
		CornerRadius = 12,
		StrokeThickness = 2,
		HeldStrokeThickness = 3,
		PaddingX = 8,
		PaddingY = 4,
		MinTextSize = 10,
		MaxTextSize = 15,
		RightMargin = 12,
		-- Clears desktop snack bar (1, -12, height 56) and buff chip (1, -74, height 34).
		BottomOffset = 116,
		-- Matches SnackStandUI's narrow-touch breakpoint (bar at -144, buff at -206).
		NarrowTouchWidth = 580,
		NarrowTouchBottomOffset = 248,
		-- Fallback clearance on touch screens before TouchGui.JumpButton is measured.
		TouchBottomOffset = 148,
		JumpButtonGap = 12,
		InkColor = Color3.fromRGB(48, 27, 66),
		IdleColor = Color3.fromRGB(255, 249, 230),
		HeldColor = Color3.fromRGB(255, 216, 94),
		PutAwayKey = Enum.KeyCode.Q,
		-- ButtonY is taken by BabyGift's ProximityPrompt; ButtonR1 is free with Backpack hidden.
		GamepadToggleKey = Enum.KeyCode.ButtonR1,
	}),
	-- Skinned rig clips (Blender pipeline, PR #416). Uploaded by the owner from Roblox Studio on
	-- Dec 13 2026; the rigs themselves are assets/Rigs/*.rbxm (ReplicatedStorage.Assets.Rigs).
	-- 0 = not uploaded: callers fall back to the procedural BabyAnims / BlobLife motion.
	Animations = table.freeze({
		Blob = table.freeze({
			Idle = 84636956016877, -- 2.0 s loop
			Gulp = 71509679741617,
			MegaPop = 85237703367349,
			TierUp = 126369646880590,
		}),
		-- Keys match the signature moves in shared/BabyAnims.luau, plus Hatch.
		Baby = table.freeze({
			Hatch = 77737113325972, -- 2.0 s, egg rocks, shell pops, baby lands
			Wobble = 95888726215382,
			Squash = 132965489139549,
			Spin = 127153356852617,
			Roll = 72483402515126,
			Pop = 91715123262681,
			Shake = 75462429870923,
			Jiggle = 105150852415178,
			Hop = 72630621341357,
			Float = 115491681695234,
			Tumble = 137681435560951,
			Stretch = 103402352825466,
			Pulse = 72698196872714,
		}),
		FadeSeconds = 0.15,
	}),
	-- Berry Bay timing meter (issue #430). After a throw toward your own blob, a cursor sweeps
	-- a rail for 2 * Period seconds. A manual throw the server receives inside the gold window
	-- pays BonusCoins extra. The server decides the hit from its own clock (FeedTimingMath).
	BerryBay = table.freeze({
		Period = 0.9, -- seconds for one sweep end to end
		Window = 0.22, -- seconds of gold per sweep (about a quarter of the rail)
		BonusCoins = 2,
	}),
	-- The button is 12 studs from the blob. Cover the spawn-facing side too.
	PopReach = table.freeze({
		ButtonOffset = 12,
		ButtonRange = 10,
		BlobRange = 16, -- smallest reach; grows with the body so big blobs pop from outside
		BlobRangeMax = 43, -- PlotSpawn starts 44 studs out; its edge must never POP
		SurfaceMargin = 5, -- studs past the blob's skin
		MinFacingDot = 0.5,
	}),
	-- Game feel overhaul (Dec 2026). Every effect here is skipped or softened under Reduced Motion.
	-- Throw flight shape (client/FoodFx.luau via shared/ThrowArc.luau).
	ThrowJuice = table.freeze({
		Ease = 1.35, -- progress power: slower out of the hand, fast into the mouth (1 = linear)
		LaunchShare = 0.18, -- share of the flight spent popping out of the hand
		LaunchFrom = 0.55,
		LaunchOvershoot = 1.15,
		SwallowShare = 0.14, -- share of the flight spent shrinking into the mouth
		SwallowTo = 0.6,
		PoolPerFood = 6, -- spare models kept per food id instead of Clone + Destroy
	}),
	-- Trauma camera shake (client/Dopamine/CameraFx.luau, shared/TraumaMath.luau).
	-- Shake = trauma^2, so small hits stay subtle and stacked hits grow fast.
	CameraFx = table.freeze({
		MaxAngleDeg = 2.2, -- roll/pitch/yaw at trauma 1
		MaxOffsetStuds = 0.35,
		Frequency = 18, -- noise speed
		DecayPerSecond = 1.6, -- trauma lost per second
		Crit = 0.32, -- Super Bite
		Combo = table.freeze({ [10] = 0.22, [25] = 0.34, [50] = 0.5 }), -- combo milestones
		Pop = 0.6,
		PileBreak = 0.3, -- a Snack Pile breaking open
	}),
	-- Menu and button motion (client/UiStyle.luau).
	UiMotion = table.freeze({
		HoverScale = 1.05,
		HoverSeconds = 0.1,
		PanelPopFrom = 0.9, -- scale a registered panel opens from
		PanelPopSeconds = 0.2,
	}),
	-- Player saves (server/PlayerData.luau). Raise Schema only when an older server could no
	-- longer read the save safely.
	Saves = table.freeze({
		Schema = 1,
		MaxReceipts = 200,
	}),
	-- Avatar throw and cheer (client/ArmMoves.luau). Keys are { time share, arm degrees }.
	ArmMoves = table.freeze({
		BlendIn = 0.15, -- share of the move spent taking over from the walk or idle pose
		BlendOut = 0.3,
		Throw = table.freeze({
			Seconds = 0.4, -- slowest swing; faster arm levels shorten it to their cooldown
			MinSeconds = 0.12,
			Keys = table.freeze({ { 0, 60 }, { 0.3, 170 }, { 0.6, 70 }, { 1, 20 } }),
		}),
		Cheer = table.freeze({
			Seconds = 1.4,
			Keys = table.freeze({
				{ 0, 40 },
				{ 0.2, 172 },
				{ 0.4, 145 },
				{ 0.6, 172 },
				{ 0.8, 145 },
				{ 1, 60 },
			}),
		}),
	}),
	-- Other players' blobs past NearStuds animate at FarHz instead of every frame (BlobLife).
	BlobLod = table.freeze({
		NearStuds = 110,
		FarHz = 20,
	}),
}

for _, food in Config.Foods do
	table.freeze(food)
end
table.freeze(Config.Foods)
for _, sound in Config.Sounds do
	table.freeze(sound)
end
table.freeze(Config.Sounds)
table.freeze(Config.SnackSpecials)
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
table.freeze(Config.Referrals)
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
table.freeze(Config.NamePrefixes)
table.freeze(Config.NameSuffixes)
for _, list in { Config.Wardrobe.Hats, Config.Wardrobe.Themes } do
	for _, item in list do
		table.freeze(item)
	end
	table.freeze(list)
end
table.freeze(Config.Wardrobe)
table.freeze(Config.Bonuses)
for _, prize in Config.GreatGloop.Prizes do
	table.freeze(prize)
end
table.freeze(Config.GreatGloop.Prizes)
table.freeze(Config.GreatGloop)
for _, kind in Config.SurpriseDrops.Kinds do
	table.freeze(kind)
end
table.freeze(Config.SurpriseDrops.Kinds)
table.freeze(Config.SurpriseDrops)
table.freeze(Config.PopupQueue.Priority)
table.freeze(Config.PopupQueue.StaleSeconds)
table.freeze(Config.PopupQueue.SkipsTutorialWait)
table.freeze(Config.PopupQueue)
table.freeze(Config.Season.Village.Tree)
table.freeze(Config.Season.Village)
table.freeze(Config.Season)
table.freeze(Config.Performance)
table.freeze(Config.NewYear)

return table.freeze(Config)
