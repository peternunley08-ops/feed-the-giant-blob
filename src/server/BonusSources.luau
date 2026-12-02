--!strict
--[[
BonusSources: the list of every growth, coin and POP bonus in the game (issue #72).

Each source becomes a named Bonuses entry here. Feeding.throw and Blobs.pop pass the entries
to Bonuses, which applies the stacking rules and caps. This module also publishes a read-only
summary of each player's standing boosts in the "BoostsJson" attribute for the HUD chip.

Adding a new bonus: add it here with the right stack ("add" for temporary buffs, "multiply" for
progression, Bonuses.AddPass for paid passes) and nowhere else.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local MutationMath = require(ReplicatedStorage.Shared.MutationMath)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local SafeTick = require(script.Parent.SafeTick)
local Babies = require(script.Parent.Babies)
local Friends = require(script.Parent.Friends)
local LiveOps = require(script.Parent.LiveOps)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local SnackStand = require(script.Parent.SnackStand)
local StandingFeeding = require(ReplicatedStorage.Shared.StandingFeeding)
local VillageTree = require(script.Parent.VillageTree)
local Weather = require(script.Parent.Weather)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)

local PUBLISH_SECONDS = 0.5
local DOUBLE_COINS = "Double Coins"
local PLOT_PARTY = "Plot Party"

local BonusSources = {}

export type ThrowContext = {
	-- The player throwing (their Golden Snack "Yum!" buff counts on any blob they feed).
	thrower: Player,
	-- The thrower is feeding their own blob (Snack Storm only counts there).
	isOwner: boolean,
	isAuto: boolean,
	-- Yum Combo multiplier (1 for auto throws).
	combo: number,
	-- Feeding Frenzy multiplier (1 for auto throws).
	frenzy: number,
	-- Best Buddies coin bonus as a fraction (0.1 = +10%).
	buddyBonus: number,
	doubleCoins: boolean,
	-- Snack Stand multipliers for this throw (Feeding has already used the charge).
	snackMass: number,
	snackMassName: string?,
	snackCoins: number,
	-- The Nibblet slow-down on the blob being fed (1 when there is none).
	nibblet: number,
	-- Server-rolled Super Bite growth multiplier (nil or 1 when not a crit).
	superBite: number?,
}

-- Golden Snack "Yum!" buffs from Surprise drops (issue #78): player -> end time.
local yumEndsAt: { [Player]: number } = {}

local function addYum(list: { Bonuses.Entry }, player: Player)
	local endsAt = yumEndsAt[player]
	if endsAt and endsAt > workspace:GetServerTimeNow() then
		local settings = Config.SurpriseDrops
		Bonuses.Add(list, "growth", settings.YumName, settings.YumGrowthMultiplier, "add", endsAt)
	end
end

-- Returns true when a server grant starts or extends the temporary "Yum!" growth buff.
function BonusSources.GrantYum(player: Player, seconds: number): boolean
	if not (seconds > 0 and seconds < math.huge) then
		return false
	end
	local endsAt = workspace:GetServerTimeNow() + seconds
	if endsAt <= (yumEndsAt[player] or 0) then
		return false
	end
	yumEndsAt[player] = endsAt
	return true
end

local function addStorm(list: { Bonuses.Entry }, data: PlayerData.Data)
	if data.SnackStormEndsAt > workspace:GetServerTimeNow() then
		Bonuses.Add(
			list,
			"growth",
			"Snack Storm",
			Config.SnackStormMassMultiplier,
			"add",
			data.SnackStormEndsAt
		)
	end
end

-- Server-wide buffs: the Giant Feast and the current weather.
local function addWorld(list: { Bonuses.Entry })
	Bonuses.Add(list, "growth", "Giant Feast", LiveOps.MassMultiplier(), "add")
	Bonuses.Add(list, "growth", "Lit Tree", VillageTree.MassMultiplier(), "add")
	local weather = Weather.Current()
	if weather then
		Bonuses.Add(list, "growth", weather.Name, Weather.MassMultiplier(), "add")
		Bonuses.Add(list, "coins", weather.Name, Weather.CoinMultiplier(), "add")
	end
end

local function addBigBang(list: { Bonuses.Entry }, data: PlayerData.Data, kinds: { Bonuses.Kind })
	local mult = BlobMath.BigBangCoinMultiplier(data.BigBangs)
	for _, kind in kinds do
		Bonuses.Add(list, kind, "Big Bang", mult, "multiply")
	end
end

local function addWorldCoins(list: { Bonuses.Entry }, data: PlayerData.Data)
	if not Config.Season.Christmas then
		return -- worlds are off with the holiday maps (see Worlds.Init)
	end
	local unlocked = WorldMath.SanitizeUnlocked(data.UnlockedWorld)
	Bonuses.Add(
		list,
		"coins",
		WorldMath.WorldName(unlocked),
		WorldMath.CoinMultiplier(unlocked),
		"multiply"
	)
end

local function addDoubleCoins(list: { Bonuses.Entry }, owns: boolean, kinds: { Bonuses.Kind })
	if owns then
		for _, kind in kinds do
			Bonuses.AddPass(list, kind, DOUBLE_COINS, 2)
		end
	end
end

local function findBlob(owner: Player): Model?
	local map = workspace:FindFirstChild("Map")
	local candidates: { StandingFeeding.BlobCandidate<Model> } = {}
	for _, plot in CollectionService:GetTagged("Plot") do
		if map and plot:IsA("Model") and plot:IsDescendantOf(map) then
			local blob = plot:FindFirstChild("Blob")
			if blob and blob:IsA("Model") then
				local ownerId = blob:GetAttribute("OwnerUserId")
				if typeof(ownerId) == "number" then
					table.insert(candidates, { ownerUserId = ownerId, blob = blob })
				end
			end
		end
	end
	return StandingFeeding.SelectOwnedBlob(candidates, owner.UserId)
end

local function ownBlobAttrs(player: Player): StandingFeeding.OwnBlobAttrs?
	local blob = findBlob(player)
	if not blob then
		return nil
	end
	return {
		frenzyMultiplier = blob:GetAttribute("FrenzyMultiplier"),
		buddyBonusPercent = blob:GetAttribute("BuddyBonusPercent"),
	}
end

-- Live feeding bonuses on the owner's blob (same values Throw uses for self-feeds).
local function addFeeding(list: { Bonuses.Entry }, player: Player)
	StandingFeeding.Append(list, {
		yumCombo = player:GetAttribute("YumCombo"),
		ownBlob = ownBlobAttrs(player),
	})
end

local function addPopProgression(list: { Bonuses.Entry }, player: Player, mutation: string)
	if mutation ~= "None" then
		Bonuses.Add(
			list,
			"pop",
			mutation .. " blob",
			MutationMath.PayoutMultiplier(mutation),
			"multiply"
		)
	end
	Bonuses.Add(list, "pop", "Baby Helpers", 1 + Babies.PopBonus(player), "multiply")
end

-- The coin bonuses for a free Coin Bag: progression and passes, like a POP.
function BonusSources.DropCoins(data: PlayerData.Data, doubleCoins: boolean): { Bonuses.Entry }
	local list: { Bonuses.Entry } = {}
	addBigBang(list, data, { "coins" })
	addDoubleCoins(list, doubleCoins, { "coins" })
	return list
end

-- Every bonus for one throw. `data` is the thrower's.
function BonusSources.Throw(data: PlayerData.Data, context: ThrowContext): { Bonuses.Entry }
	local list: { Bonuses.Entry } = {}
	Bonuses.Add(list, "growth", "Yum Combo", context.combo, "multiply")
	Bonuses.Add(list, "growth", "Feeding Frenzy", context.frenzy, "add")
	if context.isOwner then
		addStorm(list, data)
	end
	addYum(list, context.thrower)
	addWorld(list)
	Bonuses.Add(list, "growth", context.snackMassName or "Snack", context.snackMass, "add")
	Bonuses.Add(list, "growth", "Nibblet", context.nibblet, "multiply")
	if context.superBite then
		Bonuses.Add(list, "growth", "Super Bite", context.superBite, "multiply")
	end

	Bonuses.Add(list, "coins", "Best Buddies", 1 + context.buddyBonus, "add")
	if context.isAuto or not context.isOwner then
		local bonus = Bonuses.PartyCoinBonus(Friends.CountInServer(context.thrower))
		Bonuses.Add(list, "coins", PLOT_PARTY, 1 + bonus, "add")
	end
	Bonuses.Add(list, "coins", SnackStand.SodaName(), context.snackCoins, "add")
	addWorldCoins(list, data)
	addBigBang(list, data, { "coins" })
	addDoubleCoins(list, context.doubleCoins, { "coins" })
	return list
end

-- Every bonus for `owner`'s POP. `sprinkles` is the Star Sprinkles multiplier (1 when unused).
function BonusSources.Pop(
	owner: Player,
	data: PlayerData.Data,
	mutation: string,
	doubleCoins: boolean,
	sprinkles: number
): { Bonuses.Entry }
	local list: { Bonuses.Entry } = {}
	addPopProgression(list, owner, mutation)
	addBigBang(list, data, { "pop" })
	addDoubleCoins(list, doubleCoins, { "pop" })
	Bonuses.Add(list, "pop", SnackStand.SprinklesName(), sprinkles, "add")
	return list
end

-- The boosts a player has right now on their own blob, for the HUD chip. Includes live
-- Yum Combo, Feeding Frenzy and Best Buddies so chip totals match Throw on self-feeds.
function BonusSources.Standing(
	player: Player,
	data: PlayerData.Data,
	doubleCoins: boolean
): { Bonuses.Entry }
	local list: { Bonuses.Entry } = {}
	addFeeding(list, player)
	addStorm(list, data)
	addYum(list, player)
	addWorld(list)
	local snackMass, snackCoins, snackName = SnackStand.PeekThrowMultipliers(player)
	Bonuses.Add(list, "growth", snackName or "Snack", snackMass, "add")
	Bonuses.Add(list, "coins", SnackStand.SodaName(), snackCoins, "add")
	local mutation = if MutationMath.IsValid(data.Mutation) then data.Mutation else "None"
	addPopProgression(list, player, mutation)
	addWorldCoins(list, data)
	addBigBang(list, data, { "coins", "pop" })
	addDoubleCoins(list, doubleCoins, { "coins", "pop" })
	Bonuses.Add(
		list,
		"pop",
		SnackStand.SprinklesName(),
		SnackStand.PeekPopMultiplier(player),
		"add"
	)
	return list
end

local published: { [Player]: string } = {}
local checking: { [Player]: boolean } = {}
local blobWatched: { [Player]: Model? } = {}
local blobWatchDisconnect: { [Player]: () -> () } = {}
local comboWatchDisconnect: { [Player]: () -> () } = {}
local publish: (Player) -> ()

local function disconnectBlobWatch(player: Player)
	local disconnect = blobWatchDisconnect[player]
	if disconnect then
		disconnect()
		blobWatchDisconnect[player] = nil
	end
	blobWatched[player] = nil
end

local function ensureBlobWatch(player: Player)
	local blob = findBlob(player)
	if blobWatched[player] == blob then
		return
	end
	disconnectBlobWatch(player)
	blobWatched[player] = blob
	if not blob then
		return
	end
	local frenzyConn = blob:GetAttributeChangedSignal("FrenzyMultiplier"):Connect(function()
		task.spawn(publish, player)
	end)
	local buddyConn = blob:GetAttributeChangedSignal("BuddyBonusPercent"):Connect(function()
		task.spawn(publish, player)
	end)
	blobWatchDisconnect[player] = function()
		frenzyConn:Disconnect()
		buddyConn:Disconnect()
	end
end

local function watchPlayer(player: Player)
	local conn = player:GetAttributeChangedSignal("YumCombo"):Connect(function()
		task.spawn(publish, player)
	end)
	comboWatchDisconnect[player] = function()
		conn:Disconnect()
	end
end

publish = function(player: Player)
	local data = PlayerData.Get(player)
	if not data or checking[player] then
		return
	end
	-- OwnsPass can yield on its first call; its cache answers every later call at once.
	checking[player] = true
	local doubleCoins = Purchases.OwnsPass(player, PurchaseConfig.Passes.DoubleCoins)
	checking[player] = nil
	if player.Parent ~= Players or PlayerData.Get(player) ~= data then
		return
	end
	ensureBlobWatch(player)
	local summary = Bonuses.Summarize(BonusSources.Standing(player, data, doubleCoins))
	local partyBonus = Bonuses.PartyCoinBonus(Friends.CountInServer(player))
	if partyBonus > 0 then
		table.insert(summary.items, 1, {
			name = PLOT_PARTY,
			effect = string.format("+%d%% helper / auto coins", math.round(partyBonus * 100)),
		})
	end
	local json = HttpService:JSONEncode(summary)
	if published[player] ~= json then
		published[player] = json
		player:SetAttribute("BoostsJson", json)
	end
end

function BonusSources.Init()
	Players.PlayerRemoving:Connect(function(player)
		published[player] = nil
		checking[player] = nil
		yumEndsAt[player] = nil
		disconnectBlobWatch(player)
		local disconnectCombo = comboWatchDisconnect[player]
		if disconnectCombo then
			disconnectCombo()
			comboWatchDisconnect[player] = nil
		end
	end)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	task.spawn(function()
		while true do
			SafeTick.Run("BonusSources", function()
				for _, player in Players:GetPlayers() do
					task.spawn(publish, player)
				end
			end)
			task.wait(PUBLISH_SECONDS)
		end
	end)
end

return table.freeze(BonusSources)
