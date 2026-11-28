--!strict
--[[
DropMath: the pure rules for Surprise drops (issue #78). The server calls these to roll a
drop and pick its landing spot; the client calls Odds() for the info panel. No game state
lives here, so DropMath.spec can check every rule from the Studio command bar.
]]

local Config = require(script.Parent.Config)

export type Odds = { id: string, name: string, percent: number }
-- A circle the drop must not land in, in the pad's local X/Z (studs).
export type Blocker = { x: number, z: number, radius: number }

local DropMath = {}

local settings = Config.SurpriseDrops

local function totalWeight(): number
	local total = 0
	for _, kind in settings.Kinds do
		total += math.max(kind.Weight, 0)
	end
	return total
end

-- Each kind's chance as a percent, in Config order (for the odds panel).
function DropMath.Odds(): { Odds }
	local total = totalWeight()
	local odds: { Odds } = {}
	for _, kind in settings.Kinds do
		local percent = if total > 0 then math.max(kind.Weight, 0) / total * 100 else 0
		table.insert(odds, { id = kind.Id, name = kind.Name, percent = percent })
	end
	return odds
end

-- The Gift Box's inside: the chance it holds a Snack Pile (the rest is a Coin Bag).
function DropMath.GiftSnackPercent(): number
	local snack = math.max(settings.GiftSnackWeight, 0)
	local total = snack + math.max(settings.GiftCoinWeight, 0)
	return if total > 0 then snack / total * 100 else 50
end

-- "45%", "2.5%": whole numbers when exact, one decimal otherwise.
function DropMath.FormatPercent(percent: number): string
	local rounded = math.round(percent * 10) / 10
	if rounded % 1 == 0 then
		return string.format("%d%%", rounded)
	end
	return string.format("%.1f%%", rounded)
end

-- Rolls a kind id. `roll` is a number in [0, 1).
function DropMath.KindForRoll(roll: number): string
	local target = math.clamp(roll, 0, 1) * totalWeight()
	local running = 0
	for _, kind in settings.Kinds do
		running += math.max(kind.Weight, 0)
		if target < running then
			return kind.Id
		end
	end
	return settings.Kinds[#settings.Kinds].Id
end

-- The Gift Box's inside for a roll in [0, 1): "SnackPile" or "CoinBag".
function DropMath.GiftForRoll(roll: number): string
	return if roll * 100 < DropMath.GiftSnackPercent() then "SnackPile" else "CoinBag"
end

function DropMath.IsKind(id: any): boolean
	if typeof(id) ~= "string" then
		return false
	end
	for _, kind in settings.Kinds do
		if kind.Id == id then
			return true
		end
	end
	return false
end

function DropMath.KindName(id: string): string
	for _, kind in settings.Kinds do
		if kind.Id == id then
			return kind.Name
		end
	end
	return id
end

-- Mass for a Snack Pile: a share of the current POP mass, so it scales with every tier.
function DropMath.SnackMass(popMass: number, multiplier: number): number
	return math.max(popMass * settings.SnackMassShare * multiplier, 0)
end

-- Coins before Bonuses for a Coin Bag: CoinIncomeSeconds of the player's throwing income.
-- `coinsPerThrow` is the food's coins times the tier's coin multiplier.
function DropMath.CoinBase(coinsPerThrow: number, cooldown: number, multiplier: number): number
	if not (cooldown > 0) then
		return 1
	end
	return math.max(
		1,
		math.floor(coinsPerThrow / cooldown * settings.CoinIncomeSeconds * multiplier)
	)
end

local function isFree(x: number, z: number, blockers: { Blocker }): boolean
	for _, blocker in blockers do
		local dx, dz = x - blocker.x, z - blocker.z
		if dx * dx + dz * dz < blocker.radius * blocker.radius then
			return false
		end
	end
	return true
end

-- Picks a free landing spot on a pad of half-size halfX by halfZ (pad-local studs), keeping
-- `margin` from the edge and out of every blocker. `nextNumber` returns a number in [0, 1).
-- Returns nil when no free spot turns up in Config.SurpriseDrops.SpotTries tries.
function DropMath.PickSpot(
	nextNumber: () -> number,
	halfX: number,
	halfZ: number,
	margin: number,
	blockers: { Blocker }
): (number?, number?)
	local spanX, spanZ = halfX - margin, halfZ - margin
	if spanX <= 0 or spanZ <= 0 then
		return nil, nil
	end
	for _ = 1, settings.SpotTries do
		local x = (nextNumber() * 2 - 1) * spanX
		local z = (nextNumber() * 2 - 1) * spanZ
		if isFree(x, z, blockers) then
			return x, z
		end
	end
	return nil, nil
end

return table.freeze(DropMath)
