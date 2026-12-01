--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnackStandMath = require(ReplicatedStorage.Shared.SnackStandMath)
local SafeTick = require(script.Parent.SafeTick)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local SnackStand = {}
local scheduleOffset = if RunService:IsStudio() then Config.ScheduleOffsetSeconds else 0
local stockWindow = -math.huge
local stock: { string } = {}
local allSlotsMask = bit32.lshift(1, Config.SnackStandSlots) - 1
local initialized: { [Player]: boolean } = {}
local soda = assert(SnackStandMath.GetSpecial("FizzySoda"))
local sprinkles = assert(SnackStandMath.GetSpecial("StarSprinkles"))

type Effects = { ActiveSnackId: string, ActiveSnackUses: number, FizzySodaEndsAt: number }

local function now(): number
	return os.time() + scheduleOffset
end

local function activeSpecial(data: Effects)
	local uses = data.ActiveSnackUses
	if typeof(uses) == "number" and uses > 0 and uses % 1 == 0 then
		local special = SnackStandMath.GetSpecial(data.ActiveSnackId)
		if special and special.Kind == "MassCharges" then
			return special
		end
	end
	return nil
end

local function sodaExpiry(data: Effects, timestamp: number): number
	local expires = data.FizzySodaEndsAt
	return if typeof(expires) == "number"
			and expires > timestamp
			and expires < math.huge
		then expires
		else 0
end

function SnackStand.RestoreEffects(data: Effects, timestamp: number)
	if not activeSpecial(data) then
		data.ActiveSnackId = ""
		data.ActiveSnackUses = 0
	end
	data.FizzySodaEndsAt = sodaExpiry(data, timestamp)
end

local function syncEffects(player: Player, data: PlayerData.Data)
	player:SetAttribute("ActiveSnackId", data.ActiveSnackId)
	player:SetAttribute("ActiveSnackUses", data.ActiveSnackUses)
	player:SetAttribute("FizzySodaEndsAt", data.FizzySodaEndsAt)
	player:SetAttribute("NextPopDouble", data.NextPopDouble)
end

local function syncBag(player: Player, data: PlayerData.Data, window: number?)
	local activeWindow = window or stockWindow
	player:SetAttribute("SnackBagJson", HttpService:JSONEncode(data.SnackBag))
	player:SetAttribute(
		"SnackBoughtMaskJson",
		HttpService:JSONEncode({
			Window = activeWindow,
			Mask = data.SnackBought[tostring(activeWindow)] or 0,
		})
	)
end

local function pruneBought(data: PlayerData.Data, window: number?)
	local key = tostring(window or stockWindow)
	local bought: any = data.SnackBought
	local mask = if typeof(bought) == "table" then bought[key] else nil
	data.SnackBought = {}
	if typeof(mask) == "number" and mask % 1 == 0 and mask > 0 and mask <= allSlotsMask then
		data.SnackBought[key] = mask
	end
end

local function initializePlayer(player: Player)
	local data = PlayerData.Get(player)
	if not data or initialized[player] then
		return
	end
	local bag: any = data.SnackBag
	data.SnackBag = {}
	if typeof(bag) == "table" then
		for _, entry in ipairs(bag) do
			if typeof(entry) == "table" and typeof(entry.Id) == "string" then
				local special = SnackStandMath.GetSpecial(entry.Id)
				local uses = entry.Uses
				if
					special
					and typeof(uses) == "number"
					and uses % 1 == 0
					and uses > 0
					and uses <= (special.Charges or 1)
				then
					table.insert(data.SnackBag, { Id = special.Id, Uses = uses })
					if #data.SnackBag >= Config.SnackBagMaxSlots then
						break
					end
				end
			end
		end
	end
	data.NextPopDouble = data.NextPopDouble == true
	SnackStand.RestoreEffects(data, workspace:GetServerTimeNow())
	pruneBought(data)
	initialized[player] = true
	syncBag(player, data)
	syncEffects(player, data)
end

type StockSnapshot = { Window: number, EndsAt: number, Stock: { string } }

local function assertSnapshot(snapshot: StockSnapshot)
	local endsWindow = SnackStandMath.WindowIndex(snapshot.EndsAt - 1)
	assert(endsWindow == snapshot.Window, "Snack stock snapshot ends before its window rolls")
	assert(#snapshot.Stock == Config.SnackStandSlots, "Snack stock snapshot slot count")
end

local function publishSnapshot(snapshot: StockSnapshot)
	assertSnapshot(snapshot)
	local published = {
		Window = snapshot.Window,
		EndsAt = snapshot.EndsAt - scheduleOffset,
		Stock = snapshot.Stock,
	}
	ReplicatedStorage:SetAttribute("SnackStockSnapshotJson", HttpService:JSONEncode(published))
end

local function refreshStock(timestamp: number)
	local window = SnackStandMath.WindowIndex(timestamp)
	if window == stockWindow then
		return
	end
	local nextStock = SnackStandMath.StockForWindow(window)
	publishSnapshot({
		Window = window,
		EndsAt = SnackStandMath.NextRestockAt(timestamp),
		Stock = nextStock,
	})
	for player in initialized do
		local data = PlayerData.Get(player)
		if data then
			pruneBought(data, window)
			syncBag(player, data, window)
		end
	end
	-- Commit only after every player is synced. A throw before that retries next tick.
	stock = nextStock
	stockWindow = window
end

local function buySnack(player: Player, clientWindow: number, slotIndex: number)
	local timestamp = now()
	local liveWindow = SnackStandMath.WindowIndex(timestamp)
	if liveWindow ~= stockWindow then
		refreshStock(timestamp)
	end
	if clientWindow ~= stockWindow then
		return
	end
	initializePlayer(player)
	local data = PlayerData.Get(player)
	local special = stock[slotIndex] and SnackStandMath.GetSpecial(stock[slotIndex])
	if not data or not special or #data.SnackBag >= Config.SnackBagMaxSlots then
		return
	end
	local key = tostring(stockWindow)
	local mask = data.SnackBought[key] or 0
	local slotBit = bit32.lshift(1, slotIndex - 1)
	if
		bit32.band(mask, slotBit) ~= 0
		or not PlayerData.AddCash(player, -SnackStandMath.Price(special.Id, data.FoodLevel))
	then
		return
	end
	data.SnackBought[key] = bit32.bor(mask, slotBit)
	table.insert(data.SnackBag, { Id = special.Id, Uses = special.Charges or 1 })
	syncBag(player, data)
end

-- Puts a free snack in the bag (referral rewards). False when the bag is full.
function SnackStand.GiveSnack(player: Player, specialId: string): boolean
	initializePlayer(player)
	local data = PlayerData.Get(player)
	local special = SnackStandMath.GetSpecial(specialId)
	if not data or not special or #data.SnackBag >= Config.SnackBagMaxSlots then
		return false
	end
	table.insert(data.SnackBag, { Id = special.Id, Uses = special.Charges or 1 })
	syncBag(player, data)
	return true
end

local function useSnack(player: Player, bagIndex: number)
	initializePlayer(player)
	local data = PlayerData.Get(player)
	local entry = data and data.SnackBag[bagIndex]
	local special = entry and SnackStandMath.GetSpecial(entry.Id)
	if not data or not entry or not special then
		return
	end
	if special.Kind == "MassCharges" then
		if data.ActiveSnackUses > 0 and data.ActiveSnackId ~= special.Id then
			return
		end
		data.ActiveSnackId = special.Id
		data.ActiveSnackUses += entry.Uses
	elseif special.Kind == "CoinTimer" then
		local timestamp = workspace:GetServerTimeNow()
		data.FizzySodaEndsAt = math.max(timestamp, sodaExpiry(data, timestamp))
			+ assert(special.DurationSeconds, "CoinTimer requires a duration")
	elseif special.Kind == "NextPopDouble" then
		if data.NextPopDouble then
			return
		end
		data.NextPopDouble = true
	else
		return
	end
	table.remove(data.SnackBag, bagIndex)
	syncBag(player, data)
	syncEffects(player, data)
end

local function sodaMultiplier(data: PlayerData.Data?): number
	return if data and sodaExpiry(data, workspace:GetServerTimeNow()) > 0
		then soda.Multiplier
		else 1
end

-- The Snack Stand boosts the next manual throw would get, without using a charge.
-- Returns the mass multiplier, the coin multiplier and the mass snack's name. Bonuses
-- adds them to the other buffs (see BonusSources).
function SnackStand.PeekThrowMultipliers(player: Player): (number, number, string?)
	local data = PlayerData.Get(player)
	local special = data and activeSpecial(data)
	return if special then special.Multiplier else 1,
		sodaMultiplier(data),
		if special then special.Name else nil
end

function SnackStand.SodaName(): string
	return soda.Name
end

function SnackStand.SprinklesName(): string
	return sprinkles.Name
end

-- Like PeekThrowMultipliers, and uses one mass charge for a manual throw.
function SnackStand.ConsumeThrowMultipliers(
	player: Player,
	isAuto: boolean
): (number, number, string?)
	local data = PlayerData.Get(player)
	local coinMultiplier = sodaMultiplier(data)
	local special = data and activeSpecial(data)
	if isAuto or not data or not special then
		return 1, coinMultiplier, nil
	end
	data.ActiveSnackUses -= 1
	if data.ActiveSnackUses == 0 then
		data.ActiveSnackId = ""
	end
	syncEffects(player, data)
	return special.Multiplier, coinMultiplier, special.Name
end

function SnackStand.PeekPopMultiplier(player: Player): number
	local data = PlayerData.Get(player)
	return if data and data.NextPopDouble == true then sprinkles.Multiplier else 1
end

function SnackStand.ConsumePopMultiplier(player: Player): number
	local data = PlayerData.Get(player)
	if data and data.NextPopDouble == true then
		data.NextPopDouble = false
		syncEffects(player, data)
		return sprinkles.Multiplier
	end
	return 1
end

function SnackStand.StudioSetWindowOffset(seconds: number)
	if RunService:IsStudio() and seconds % 1 == 0 then
		scheduleOffset = seconds
		local timestamp = now()
		local window = SnackStandMath.WindowIndex(timestamp)
		if window == stockWindow then
			publishSnapshot({
				Window = stockWindow,
				EndsAt = SnackStandMath.NextRestockAt(timestamp),
				Stock = stock,
			})
		else
			refreshStock(timestamp)
		end
	end
end

local function validateIndex(limit: number)
	return function(index: any, ...: any): boolean
		return select("#", ...) == 0
			and typeof(index) == "number"
			and index % 1 == 0
			and index >= 1
			and index <= limit
	end
end

function SnackStand.Init()
	refreshStock(now())
	PlayerData.CashChanged:Connect(initializePlayer)
	for _, player in Players:GetPlayers() do
		initializePlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		initialized[player] = nil
	end)
	local validateBuy = function(window: any, slotIndex: any, ...: any): boolean
		return select("#", ...) == 0
			and typeof(window) == "number"
			and window % 1 == 0
			and window < math.huge
			and window > -math.huge
			and validateIndex(Config.SnackStandSlots)(slotIndex)
	end
	RemoteGuard.On(RemoteNames.BuySnack, 2, validateBuy, buySnack)
	RemoteGuard.On(RemoteNames.UseSnack, 6, validateIndex(Config.SnackBagMaxSlots), useSnack)
	task.spawn(function()
		while true do
			task.wait(1)
			SafeTick.Run("SnackStand", function()
				refreshStock(now())
			end)
		end
	end)
end

return table.freeze(SnackStand)
