--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnackStandMath = require(ReplicatedStorage.Shared.SnackStandMath)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local SnackStand = {}
local scheduleOffset = if RunService:IsStudio() then Config.ScheduleOffsetSeconds else 0
local stockWindow = -math.huge
local stock: { string } = {}
local allSlotsMask = bit32.lshift(1, Config.SnackStandSlots) - 1
local initialized: { [Player]: boolean } = {}
local active: { [Player]: { Id: string, Remaining: number, Multiplier: number } } = {}
local sodaEndsAt: { [Player]: number } = {}
local soda = assert(SnackStandMath.GetSpecial("FizzySoda"))
local sprinkles = assert(SnackStandMath.GetSpecial("StarSprinkles"))

local function now(): number
	return os.time() + scheduleOffset
end

local function syncEffects(player: Player, data: PlayerData.Data)
	local buff = active[player]
	player:SetAttribute("ActiveSnackId", if buff then buff.Id else "")
	player:SetAttribute("ActiveSnackUses", if buff then buff.Remaining else 0)
	player:SetAttribute("FizzySodaEndsAt", sodaEndsAt[player] or 0)
	player:SetAttribute("NextPopDouble", data.NextPopDouble)
end

local function syncBag(player: Player, data: PlayerData.Data)
	player:SetAttribute("SnackBagJson", HttpService:JSONEncode(data.SnackBag))
	player:SetAttribute("SnackBoughtMask", data.SnackBought[tostring(stockWindow)] or 0)
end

local function pruneBought(data: PlayerData.Data)
	local key = tostring(stockWindow)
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
	pruneBought(data)
	initialized[player] = true
	syncBag(player, data)
	syncEffects(player, data)
end

local function refreshStock(timestamp: number)
	local window = SnackStandMath.WindowIndex(timestamp)
	if window == stockWindow then
		return
	end
	stockWindow = window
	stock = SnackStandMath.StockForWindow(window)
	ReplicatedStorage:SetAttribute("SnackStockJson", HttpService:JSONEncode(stock))
	ReplicatedStorage:SetAttribute("SnackStockEndsAt", SnackStandMath.NextRestockAt(timestamp))
	ReplicatedStorage:SetAttribute("SnackStockWindow", window)
	for player in initialized do
		local data = PlayerData.Get(player)
		if data then
			pruneBought(data)
			syncBag(player, data)
		end
	end
end

local function buySnack(player: Player, slotIndex: number)
	local timestamp = now()
	if SnackStandMath.WindowIndex(timestamp) ~= stockWindow then
		refreshStock(timestamp)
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

local function useSnack(player: Player, bagIndex: number)
	initializePlayer(player)
	local data = PlayerData.Get(player)
	local entry = data and data.SnackBag[bagIndex]
	local special = entry and SnackStandMath.GetSpecial(entry.Id)
	if not data or not entry or not special then
		return
	end
	if special.Kind == "MassCharges" then
		local buff = active[player]
		if buff and buff.Id ~= special.Id then
			return
		end
		active[player] = {
			Id = special.Id,
			Remaining = entry.Uses + (if buff then buff.Remaining else 0),
			Multiplier = special.Multiplier,
		}
	elseif special.Kind == "CoinTimer" then
		sodaEndsAt[player] = math.max(now(), sodaEndsAt[player] or 0)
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

local function specialName(id: string): string
	local special = SnackStandMath.GetSpecial(id)
	return if special then special.Name else id
end

-- The Snack Stand boosts the next manual throw would get, without using a charge.
-- Returns the mass multiplier, the coin multiplier and the mass snack's name. Bonuses
-- adds them to the other buffs (see BonusSources).
function SnackStand.PeekThrowMultipliers(player: Player): (number, number, string?)
	local coinMultiplier = if now() < (sodaEndsAt[player] or 0) then soda.Multiplier else 1
	local buff = active[player]
	if not buff then
		return 1, coinMultiplier, nil
	end
	return buff.Multiplier, coinMultiplier, specialName(buff.Id)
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
	local coinMultiplier = if now() < (sodaEndsAt[player] or 0) then soda.Multiplier else 1
	local buff = active[player]
	if isAuto or not buff then
		return 1, coinMultiplier, nil
	end
	buff.Remaining -= 1
	if buff.Remaining == 0 then
		active[player] = nil
	end
	local data = PlayerData.Get(player)
	if data then
		syncEffects(player, data)
	end
	return buff.Multiplier, coinMultiplier, specialName(buff.Id)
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
		refreshStock(now())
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
		active[player] = nil
		sodaEndsAt[player] = nil
	end)
	RemoteGuard.On(RemoteNames.BuySnack, 2, validateIndex(Config.SnackStandSlots), buySnack)
	RemoteGuard.On(RemoteNames.UseSnack, 6, validateIndex(Config.SnackBagMaxSlots), useSnack)
	task.spawn(function()
		while true do
			task.wait(1)
			refreshStock(now())
		end
	end)
end

return table.freeze(SnackStand)
