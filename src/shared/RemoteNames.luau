--!strict

return table.freeze({
	Throw = "Throw",
	BuyFood = "BuyFood",
	BuyArm = "BuyArm",
	SetAutoThrow = "SetAutoThrow",
	ClaimDaily = "ClaimDaily",
	RedeemCode = "RedeemCode",
	ClaimAdvent = "ClaimAdvent",
	HatchEgg = "HatchEgg",
	EquipBaby = "EquipBaby",
	FoodThrown = "FoodThrown",
	AdminFeast = "AdminFeast",
	Shout = "Shout",
	BuySnack = "BuySnack",
	UseSnack = "UseSnack",
	BigBang = "BigBang",
	SelectShape = "SelectShape",
	SetName = "SetName",
	EquipCosmetic = "EquipCosmetic",
	GrabDrop = "GrabDrop",
	DropGrabbed = "DropGrabbed",
	DropReward = "DropReward",
	GiftBaby = "GiftBaby",
	-- Baby clothes (#361): InstanceId, slot name, value ("" / 0 / true takes it off).
	DressBaby = "DressBaby",
	-- The Great Gloop (issue #80).
	AdminGloop = "AdminGloop",
	GloopFed = "GloopFed",
	GloopReward = "GloopReward",
	-- Wish lantern dock (issue #216): picked color up, released lantern out to everyone.
	WishLantern = "WishLantern",
	WishLanternReleased = "WishLanternReleased",
	-- Snowballs (issue #222): the aim point of a throw (client to server), and where one landed
	-- (server to every client, which draws the puff).
	SnowballThrow = "SnowballThrow",
	SnowballImpact = "SnowballImpact",
	-- Hillside lodge guestbook (issue #236): preset sticker index up, capped stamp list out.
	LodgeStamp = "LodgeStamp",
	LodgeGuestbookSync = "LodgeGuestbookSync",
	-- Settings panel (issue #275): music volume, sound effects volume, reduced motion.
	SaveSettings = "SaveSettings",
	-- Golden Egg (issue #279): buy request up, status reply ("ok", "full", "coins") down.
	BuyGoldenEgg = "BuyGoldenEgg",
	-- Starter blob picker on first join (issue #300): one of Config.StarterBlobs.Looks.
	PickStarterBlob = "PickStarterBlob",
	-- Worlds (issue #301): sequential coin-gate unlock request by world id.
	BuyWorld = "BuyWorld",
	-- Worlds travel panel (issue #333): Go to an owned world by id.
	TravelWorld = "TravelWorld",
	-- Daily Task Board (issue #298): claim one task by id or "bonus" for the free egg.
	ClaimTask = "ClaimTask",
	-- Blob Pass (issue #302): tier + track claim request up, status reply down.
	ClaimBlobPass = "ClaimBlobPass",
	-- Plaza bell (issue #335): no args; the server checks reach + cooldown, then adds a short sparkle.
	RingBell = "RingBell",
	-- POP button: asks the server directly; a held prompt loses to any nearer E prompt.
	PopNow = "PopNow",
	-- Server to one client: values only that player's own UI reads (server PrivateState.luau).
	PrivateState = "PrivateState",
})
