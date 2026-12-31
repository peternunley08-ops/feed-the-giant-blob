--!strict
-- Profiles and cash changes stay on the server; ProfileStore handles saving and shutdown.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ProfileStore = require(script.Parent.Packages.ProfileStore)

export type EggEntry =
	{ Id: string, DropAt: number, HatchAt: number, Rarity: string, BabyId: string }
export type BabyEntry = { InstanceId: string, BabyId: string, Rarity: string }

export type Data = {
	Schema: number,
	Cash: number,
	PurchaseIds: { string },
	RedeemedCodes: { [string]: boolean },
	Tier: number,
	Mass: number,
	FoodLevel: number,
	-- Blob Babies (M19).
	Eggs: { EggEntry },
	Babies: { BabyEntry },
	EquippedBabies: { string },
	-- Baby clothes (#361): InstanceId -> { [slot]: value }, checked by Shared.BabyDress.
	BabyOutfits: { [string]: { [string]: string | number | boolean } },
	-- Golden Eggs bought (issue #279); every Config.GoldenEgg.PityEvery-th one is Epic or better.
	GoldenEggs: number,
	ArmLevel: number,
	Pops: number,
	BestBlobSize: number, -- Peak height in hundredths of a stud.
	TiersUnlocked: { [string]: boolean },
	-- POP Mutations (M11): current blob mutation, pity counter, and unlocked "Tier:Mutation" Dex cells.
	Mutation: string,
	LuckyMeter: number,
	DexCells: { [string]: boolean },
	DexClaimedRows: { [string]: boolean },
	DexClaimedCols: { [string]: boolean },
	Cosmetics: { [string]: boolean },
	SnackStormEndsAt: number,
	AutoThrow: boolean,
	-- M13 Snack Stand
	SnackBag: { { Id: string, Uses: number } },
	SnackBought: { [string]: number },
	ActiveSnackId: string,
	ActiveSnackUses: number,
	FizzySodaEndsAt: number,
	NextPopDouble: boolean,
	DailyStreak: number,
	DailyLoginCount: number,
	DailyGoalClaimed: boolean,
	AdventDoors: { Year: number, Mask: number, GiftClaimed: boolean },
	LastDailyClaim: number,
	-- Daily Streak 2.0 (M5): weekly streak savers, Day 7 mutation flag, and unlocked cosmetics.
	StreakSavers: number,
	StreakSaverWeek: number,
	GuaranteedMutation: boolean,
	TutorialDone: boolean,
	ReferredByUserId: number,
	ReferralRewarded: boolean,
	InviterThanksTriggered: boolean,
	InviterThanksDay: number,
	InviterThanksToday: number,
	-- Pacific day index of the last blob baby gift this player gave (idea #22).
	BabyGiftDay: number,
	-- Rewarded friends who joined from this player's invite, and whether the Buddy Burger was given.
	ReferralJoins: number,
	BuddyBurgerGiven: boolean,
	LastSeenVersion: string,
	LastOnline: number,
	MythicEarned: { [string]: boolean },
	HubAreasDone: { [string]: boolean },
	GloopHelps: number,
	BigBangs: number,
	RainbowPops: number,
	Shapes: { [string]: boolean },
	Shape: string,
	Equipped: { Hat: string, Theme: string, NamePrefix: number, NameSuffix: number },
	-- The Great Gloop (issue #80): earned by POP helpers, never sold for Robux.
	GloopTokens: number,
	-- Weekly Limited Blob: POPs counted toward this week's item (reset when the week id changes).
	WeeklyLimitedWeek: number,
	WeeklyLimitedPops: number,
	-- Settings panel (issue #275): volumes 0..1, checked and published by Settings.luau.
	MusicVolume: number,
	SfxVolume: number,
	ReducedMotion: boolean,
	WorldArrow: boolean, -- Settings toggle for the arrow to the next world gate (off by default)
	LeashOff: boolean, -- Settings toggle (#361): true = pets float behind with no leash line
	-- First-join starter blob look (issue #300): "" until picked (returning saves get Lime, their old green).
	StarterBlob: string,
	-- Worlds (issue #301): highest unlocked world index (1 = Spawn, 2 = Sky Islands, 3 = Hillside Lodge).
	UnlockedWorld: number,
	-- Daily Task Board (issue #298): UTC day id, per-task progress/claims, free egg bonus, visited plots.
	DailyTasks: {
		Day: number,
		Progress: { [string]: number },
		Claimed: { [string]: boolean },
		BonusClaimed: boolean,
		Visited: { [string]: boolean },
	},
	-- Starter chain (issue #363): current step (0 = not resolved yet, past the end = done) and
	-- progress on it. TaskBoard resolves 0 on load: saves with POPs skip the chain.
	StarterStep: number,
	StarterProgress: number,
	-- Blob Pass (issue #302): season XP and bitmasks of claimed Free / Premium tier rewards.
	BlobPass: { SeasonId: string, Xp: number, FreeMask: number, PremiumMask: number },
}
type Profile = {
	Data: Data,
	LastSavedData: { PurchaseIds: { string }? }?,
	IsActive: (self: Profile) -> boolean,
	AddUserId: (self: Profile, userId: number) -> (),
	Reconcile: (self: Profile) -> (),
	EndSession: (self: Profile) -> (),
	Save: (self: Profile) -> (),
	-- Missing on the Studio fallback profile, which has no saved messages.
	MessageHandler: ((self: Profile, fn: (any, () -> ()) -> ()) -> ())?,
	OnLastSave: { Connect: (self: any, callback: (string) -> ()) -> any }?,
	OnSessionEnd: { Connect: (self: any, callback: () -> ()) -> any },
}

-- Integers above this lose precision in Luau; this is a numeric limit, not an economy cap.
local MAX_SAFE_CASH = 2 ^ 53 - 1
local LOAD_TIMEOUT_SECONDS = 15
local LOAD_FAILURE = "Your data couldn't load safely. Please rejoin in a moment."
local TEMPLATE: Data = {
	Schema = Config.SaveSchema,
	Cash = Config.StartingCash,
	PurchaseIds = {},
	RedeemedCodes = {},
	-- Tier, food, and arm levels index the corresponding Config arrays from 1.
	Tier = 1,
	Mass = 0,
	FoodLevel = 1,
	-- Blob Babies (M19).
	Eggs = {},
	Babies = {},
	EquippedBabies = {},
	BabyOutfits = {},
	GoldenEggs = 0,
	ArmLevel = 1,
	Pops = 0,
	BestBlobSize = 0,
	TiersUnlocked = { Green = true },
	-- POP Mutations (M11): mutations are free only; DexCells tracks unlocked "Tier:Mutation" keys.
	Mutation = "None",
	LuckyMeter = 0,
	DexCells = { ["1:None"] = true },
	DexClaimedRows = {},
	DexClaimedCols = {},
	Cosmetics = {},
	SnackStormEndsAt = 0,
	AutoThrow = false,
	-- M13 Snack Stand
	SnackBag = {},
	SnackBought = {},
	ActiveSnackId = "",
	ActiveSnackUses = 0,
	FizzySodaEndsAt = 0,
	NextPopDouble = false,
	DailyStreak = 0,
	DailyLoginCount = 0,
	DailyGoalClaimed = false,
	AdventDoors = { Year = 0, Mask = 0, GiftClaimed = false },
	LastDailyClaim = 0,
	-- Daily Streak 2.0 (M5): players start with a weekly saver; Cosmetics stores unlocked ids.
	StreakSavers = Config.DailyWeeklySavers,
	StreakSaverWeek = 0,
	GuaranteedMutation = false,
	TutorialDone = false,
	-- Set once by Referrals when this player first joins through a friend's invite.
	ReferredByUserId = 0,
	ReferralRewarded = false,
	InviterThanksTriggered = false,
	InviterThanksDay = 0,
	InviterThanksToday = 0,
	BabyGiftDay = 0,
	ReferralJoins = 0,
	BuddyBurgerGiven = false,
	LastSeenVersion = "",
	-- os.time() of the last leave or periodic stamp; 0 means a brand-new profile (no offline fill).
	LastOnline = 0,
	MythicEarned = {},
	HubAreasDone = {},
	GloopHelps = 0,
	BigBangs = 0,
	RainbowPops = 0,
	Shapes = { Round = true },
	Shape = "Round",
	-- Blob Wardrobe: what is worn. Name indexes 0 mean "no name yet".
	-- integration: owned cosmetics share the Daily Streak 2.0 Cosmetics set above.
	Equipped = { Hat = "", Theme = "Classic", NamePrefix = 0, NameSuffix = 0 },
	GloopTokens = 0,
	WeeklyLimitedWeek = 0,
	WeeklyLimitedPops = 0,
	MusicVolume = Config.Music.Volume,
	SfxVolume = Config.Settings.SfxDefault,
	ReducedMotion = false,
	WorldArrow = false,
	LeashOff = false,
	StarterBlob = "",
	UnlockedWorld = 1,
	DailyTasks = {
		Day = 0,
		Progress = {},
		Claimed = {},
		BonusClaimed = false,
		Visited = {},
	},
	StarterStep = 0,
	StarterProgress = 0,
	BlobPass = { SeasonId = "", Xp = 0, FreeMask = 0, PremiumMask = 0 },
}
-- Even a Studio session with API access must never acquire a live player's lock.
local storeName = if RunService:IsStudio() then "PlayerData_Studio" else "PlayerData"
local Store = ProfileStore.New(storeName, TEMPLATE)
local profiles: { [Player]: Profile } = {}
-- Weak keys: ended Studio fallback profiles are not kept alive by this registry.
local studioMemoryProfiles: { [Profile]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local loading: { [Player]: boolean } = {}
local granting: { [Profile]: boolean } = {}
local pendingReceipts: { [Profile]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local cashChanged = Instance.new("BindableEvent")

local profileLoaded = Instance.new("BindableEvent")
local messageReceived = Instance.new("BindableEvent")
local PlayerData = {
	CashChanged = cashChanged.Event,
	ProfileLoaded = profileLoaded.Event,
	-- Fires (player, message) for ProfileStore messages sent while the player was offline or elsewhere.
	MessageReceived = messageReceived.Event,
}

-- Existing profiles predate versioning. Reject future or damaged versions before Reconcile.
function PlayerData.CanLoadSchema(schema: unknown): boolean
	return schema == nil
		or (
			type(schema) == "number"
			and schema >= 0
			and schema % 1 == 0
			and schema <= Config.SaveSchema
		)
end

local function validCash(value: number): boolean
	return typeof(value) == "number" and value >= 0 and value <= MAX_SAFE_CASH and value % 1 == 0
end

-- Queues a message for any player's profile, even offline; they get it when their profile loads.
function PlayerData.SendMessage(userId: number, message: { [string]: any }): boolean
	local ok, sent = pcall(Store.MessageAsync, Store, tostring(userId), message)
	return ok and sent == true
end

function PlayerData.Get(player: Player): Data?
	local profile = profiles[player]
	return if profile and profile:IsActive() then profile.Data else nil
end

function PlayerData.Save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

local function receiptSaved(profile: Profile, purchaseId: string): boolean
	local saved = profile.LastSavedData
	local ids = saved and saved.PurchaseIds
	return ids ~= nil and table.find(ids, purchaseId) ~= nil
end

function PlayerData.ConfirmReceipt(
	profile: Profile,
	purchaseId: string,
	grant: () -> boolean
): boolean
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		return false
	end
	if studioMemoryProfiles[profile] or not profile:IsActive() or not profile.LastSavedData then
		return false
	end
	if receiptSaved(profile, purchaseId) then
		return true
	end
	if not table.find(profile.Data.PurchaseIds, purchaseId) then
		if granting[profile] then
			return false
		end
		granting[profile] = true
		local ok, granted = pcall(grant)
		granting[profile] = nil
		if not ok or granted ~= true or not profile:IsActive() then
			return false
		end
		-- Keep the grant and ID in the same write. Roblox can replay old receipts.
		table.insert(profile.Data.PurchaseIds, purchaseId)
	end

	profile:Save()
	-- Save starts an asynchronous write. A failed write can leave LastSavedData unchanged.
	for _ = 1, 10 do
		if receiptSaved(profile, purchaseId) or not profile:IsActive() then
			break
		end
		task.wait(1)
	end
	return receiptSaved(profile, purchaseId)
end

function PlayerData.ProcessReceipt(
	player: Player,
	purchaseId: string,
	grant: () -> boolean
): boolean
	local profile = profiles[player]
	if not profile or ProfileStore.DataStoreState ~= "Access" then
		return false
	end
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		return false
	end
	if receiptSaved(profile, purchaseId) then
		return true
	end
	-- A second delivery may arrive while Save is yielding. Leave it to retry
	-- instead of issuing another write or celebrating one purchase twice.
	local pending = pendingReceipts[profile]
	if not pending then
		pending = {}
		pendingReceipts[profile] = pending
	end
	if pending[purchaseId] then
		return false
	end
	pending[purchaseId] = true
	local ok, confirmed = pcall(PlayerData.ConfirmReceipt, profile, purchaseId, grant)
	pending[purchaseId] = nil
	if not ok then
		warn("[PlayerData] Receipt save failed. Waiting for a retry.")
		return false
	end
	if confirmed and profiles[player] == profile then
		-- Cosmetic signal only. Do not replicate receipt IDs or let a prompt grant anything.
		player:SetAttribute("ProductGrants", (player:GetAttribute("ProductGrants") or 0) + 1)
	end
	return confirmed
end

function PlayerData.StampOnLastSave(profile: Profile)
	local onLastSave = profile.OnLastSave
	if onLastSave then
		onLastSave:Connect(function()
			profile.Data.LastOnline = os.time()
		end)
	end
end

-- Negative whole amounts spend cash, provided the balance stays nonnegative.
function PlayerData.AddCash(player: Player, amount: number): boolean
	local data = PlayerData.Get(player)
	if
		not data
		or typeof(amount) ~= "number"
		or amount ~= amount
		or math.abs(amount) > MAX_SAFE_CASH
	then
		return false
	end
	if amount % 1 ~= 0 or not validCash(data.Cash) then
		return false
	end
	-- Check before adding so rounding cannot hide an overflow.
	if amount < -data.Cash or amount > MAX_SAFE_CASH - data.Cash then
		return false
	end

	data.Cash += amount
	cashChanged:Fire(player)
	return true
end

function PlayerData.SyncBigBang(player: Player, data: Data)
	player:SetAttribute("BigBangs", data.BigBangs)
	player:SetAttribute("RainbowPops", data.RainbowPops)
	player:SetAttribute("Shape", data.Shape)
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data.Shapes)
	player:SetAttribute("ShapesJson", if ok then encoded else nil)
end

local function newStudioProfile(): Profile
	local data = table.clone(TEMPLATE)
	-- These template collections are empty, so each fresh table is an independent copy.
	data.Eggs = {}
	data.Babies = {}
	data.EquippedBabies = {}
	data.MythicEarned = {}
	data.HubAreasDone = {}
	data.BabyOutfits = {}
	data.DexCells = table.clone(TEMPLATE.DexCells)
	data.DexClaimedRows = table.clone(TEMPLATE.DexClaimedRows)
	data.DexClaimedCols = table.clone(TEMPLATE.DexClaimedCols)
	data.Cosmetics = table.clone(TEMPLATE.Cosmetics)
	data.AdventDoors = table.clone(TEMPLATE.AdventDoors)
	data.PurchaseIds = table.clone(TEMPLATE.PurchaseIds)
	data.RedeemedCodes = {}
	data.TiersUnlocked = table.clone(TEMPLATE.TiersUnlocked)

	data.SnackBag = {}
	for index, entry in TEMPLATE.SnackBag do
		data.SnackBag[index] = table.clone(entry)
	end
	data.SnackBought = table.clone(TEMPLATE.SnackBought)
	data.Shapes = table.clone(TEMPLATE.Shapes)
	data.Equipped = table.clone(TEMPLATE.Equipped)
	data.DailyTasks = {
		Day = 0,
		Progress = {},
		Claimed = {},
		BonusClaimed = false,
		Visited = {},
	}
	data.BlobPass = table.clone(TEMPLATE.BlobPass)

	local active = true
	local sessionEnd = Instance.new("BindableEvent")
	-- Plain callbacks, not a BindableEvent: deferred signals would stamp after the final snapshot.
	local lastSaveCallbacks: { () -> () } = {}
	local lastSavedData: { PurchaseIds: { string }?, Cash: number, LastOnline: number } = {
		PurchaseIds = table.clone(data.PurchaseIds),
		Cash = data.Cash,
		LastOnline = data.LastOnline,
	}
	local function snapshotLastSaved()
		lastSavedData.PurchaseIds = table.clone(data.PurchaseIds)
		lastSavedData.Cash = data.Cash
		lastSavedData.LastOnline = data.LastOnline
	end
	return {
		Data = data,
		LastSavedData = lastSavedData,
		IsActive = function()
			return active
		end,
		AddUserId = function() end,
		Reconcile = function() end,
		Save = snapshotLastSaved,
		EndSession = function()
			if active then
				for _, callback in table.clone(lastSaveCallbacks) do
					task.spawn(callback) -- runs now; an error stays inside the callback
				end
				snapshotLastSaved()
				active = false
				sessionEnd:Fire()
				task.defer(function()
					sessionEnd:Destroy()
				end)
			end
		end,
		OnLastSave = {
			Connect = function(_: any, callback: (string) -> ())
				local function registration()
					callback("Manual")
				end
				table.insert(lastSaveCallbacks, registration)
				local connection = { Connected = true }
				function connection.Disconnect()
					if not connection.Connected then
						return
					end
					connection.Connected = false
					local index = table.find(lastSaveCallbacks, registration)
					if index then
						table.remove(lastSaveCallbacks, index)
					end
				end
				return connection
			end,
		},
		OnSessionEnd = sessionEnd.Event,
	}
end

local function submitLeaderboard(player: Player, profile: Profile)
	if not studioMemoryProfiles[profile] then
		local data = profile.Data
		LeaderboardService.Submit(player.UserId, data.Pops, data.BestBlobSize)
	end
end

local function loadPlayer(player: Player)
	if loading[player] or profiles[player] or player.Parent ~= Players then
		return
	end
	loading[player] = true
	local loadDeadline = os.clock() + LOAD_TIMEOUT_SECONDS
	-- Providing Cancel replaces ProfileStore's built-in timeout.
	local success, profile = pcall(function()
		return Store:StartSessionAsync(tostring(player.UserId), {
			Cancel = function()
				return player.Parent ~= Players or os.clock() >= loadDeadline
			end,
		})
	end)
	loading[player] = nil

	if not success or not profile then
		if player.Parent ~= Players then
			return
		end
		if not RunService:IsStudio() then
			player:Kick(LOAD_FAILURE)
			return
		end
		warn("Studio save session failed. Playing with a temporary profile that will not be saved.")
		profile = newStudioProfile()
		studioMemoryProfiles[profile] = true
	end

	if not PlayerData.CanLoadSchema(profile.Data.Schema) then
		profile:EndSession()
		if player.Parent == Players then
			player:Kick(LOAD_FAILURE)
		end
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	local data = profile.Data
	data.Schema = Config.SaveSchema
	-- Recover the tallest completed tier from legacy progression, including before a reset.
	local completedTier = if data.RainbowPops > 0 or data.BigBangs > 0
		then #Config.BlobTiers
		else BlobMath.LadderTier(data.Tier) - 1
	if data.BestBlobSize == 0 and completedTier > 0 then
		local height = Config.BlobBaseSize * BlobMath.MaxScale(completedTier)
		data.BestBlobSize = math.round(height * 100)
	end
	local owned = { Round = true } :: { [string]: boolean }
	if typeof(data.Shapes) == "table" then
		for _, shape in Config.BigBangShapes do
			if data.Shapes[shape] == true then
				owned[shape] = true
			end
		end
	end
	data.Shapes = owned
	if typeof(data.Shape) ~= "string" or not owned[data.Shape] then
		data.Shape = "Round"
	end
	if not validCash(profile.Data.Cash) then
		profile:EndSession()
		if player.Parent == Players then
			player:Kick(LOAD_FAILURE)
		end
		return
	end

	profile.OnSessionEnd:Connect(function()
		if profiles[player] == profile then
			profiles[player] = nil
			if player.Parent == Players then
				player:Kick("Your data session ended. Please rejoin to keep playing safely.")
			end
		end
	end)

	if player.Parent == Players and profile:IsActive() then
		PlayerData.StampOnLastSave(profile)
		local onLastSave = profile.OnLastSave
		if onLastSave then
			onLastSave:Connect(function(reason)
				if reason == "Shutdown" then
					submitLeaderboard(player, profile)
				end
			end)
		end
		profiles[player] = profile
		local handleMessages = profile.MessageHandler
		if handleMessages then
			handleMessages(profile, function(message, processed)
				messageReceived:Fire(player, message)
				processed()
			end)
		end
		-- Repair older saves where timing out of the tutorial could mark it complete.
		data.TutorialDone = data.Pops > 0
		player:SetAttribute("TutorialDone", data.TutorialDone)
		PlayerData.SyncBigBang(player, data)
		profileLoaded:Fire(player)
		cashChanged:Fire(player)
	else
		profile:EndSession()
		if player.Parent == Players then
			player:Kick(LOAD_FAILURE)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	local profile = profiles[player]
	profiles[player] = nil
	if profile then
		submitLeaderboard(player, profile)
		profile:EndSession()
	end
end)
LeaderboardService.Init(function()
	for player, profile in profiles do
		submitLeaderboard(player, profile)
	end
end)
Players.PlayerAdded:Connect(loadPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(loadPlayer, player)
end

return table.freeze(PlayerData)
