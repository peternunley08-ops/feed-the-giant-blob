--!strict
--[[
Bonuses: the one place where growth, coin and POP multipliers are combined (issue #72).

The server builds a list of named entries for each throw or POP (see server/BonusSources)
and calls the functions below. The client only reads the summary the server publishes in the
"BoostsJson" player attribute. It never decides a reward.

An entry: { kind = "growth" | "coins" | "pop", source = "Giant Feast", mult = 2,
            stack = "add" | "multiply", endsAt = <optional end time>, afterRounding = <optional> }
(`until` is a Luau keyword, so the end time is called `endsAt`.)

STACKING RULES
1. Temporary buffs ADD their bonus percentages: Giant Feast, Snack Storm, weather, Snack Stand
   items, Feeding Frenzy and the Best Buddies coin bonus. Feast (+100%) and Storm (+200%) give
   1 + 1 + 2 = x4, not 2 x 3 = x6. Every buff always adds something you can see.
2. Permanent progression MULTIPLIES: Big Bang, the POP mutation and equipped baby helpers.
   The Yum Combo (a skill bonus) and free server-rolled Super Bites multiply too.
3. Paid passes MULTIPLY last (Double Coins), AFTER the cap. They carry afterRounding = true:
   the pass doubles the rounded, capped amount, so a pass owner always gets exactly 2x what
   the same stack pays without it. A cap never eats into a paid pass.
4. Growth slow-downs (the Nibblet) multiply the growth stack before the cap.
5. Each kind has a cap in Config.Bonuses. Growth is capped after all growth effects (including
   Super Bite). Coin and POP stacks are capped before the Double Coins pass, which doubles the
   rounded payout.

Why the caps are where they are (worked through in Bonuses.spec):
- Growth x15. A typical big stack is max combo x1.5 x (1 + Storm 2 + Feast 1 + weather 1
  + Jelly Jumbo 3 + 4-feeder Frenzy 1) = 1.5 x 9 = x13.5, under the cap, so each one counts.
  The Comet Cupcake with a full combo is 1.5 x 10 = x15, exactly the cap.
- Coins x8 before passes. All coin buffs: 1 + Buddies 0.3 + Golden Hour 1 + Fizzy Soda 1
  = x3.3, then x2.0 for 4 Big Bangs = x6.6, under the cap. Double Coins makes it x13.2.
- POP x30 before passes. A Starry blob (x10) with 2 Big Bangs (x1.5) and Star Sprinkles
  (+100%) = x30, exactly the cap; Double Coins makes it x60. Bubbly (x3) with 4 Big Bangs,
  3 Legendary babies (x1.6) and Sprinkles = x19.2, or x38.4 with Double Coins.
]]

local Config = require(script.Parent.Config)

export type Kind = "growth" | "coins" | "pop"
export type Stack = "multiply" | "add"
export type Entry = {
	kind: Kind,
	source: string,
	mult: number,
	stack: Stack,
	endsAt: number?,
	afterRounding: boolean?,
}
export type Result = {
	kind: Kind,
	-- The final multiplier: capped, slow-downs included.
	total: number,
	-- The total before the cap (passes and growth slow-downs included).
	uncapped: number,
	-- The cap on the stack before passes.
	cap: number,
	capped: boolean,
	-- Applied in this order: beforeRounding, round, afterRounding (passes), slowDown.
	beforeRounding: number,
	afterRounding: number,
	slowDown: number,
	entries: { Entry },
}
export type SummaryItem = { name: string, effect: string }
export type Summary = { growth: number, coins: number, pop: number, items: { SummaryItem } }

local Bonuses = {}

local KIND_NAMES: { [Kind]: string } = { growth = "Growth", coins = "Coins", pop = "POP" }
local KIND_ORDER: { Kind } = { "growth", "coins", "pop" }

local function capFor(kind: Kind): number
	local caps = Config.Bonuses
	return if kind == "growth"
		then caps.GrowthCap
		elseif kind == "coins" then caps.CoinsCap
		else caps.PopCap
end

local function isUsable(mult: number): boolean
	return mult == mult and mult > 0 and mult < math.huge and mult ~= 1
end

-- Adds an entry to `list` unless it changes nothing (mult 1) or is not a valid number.
function Bonuses.Add(
	list: { Entry },
	kind: Kind,
	source: string,
	mult: number,
	stack: Stack,
	endsAt: number?
)
	if isUsable(mult) then
		table.insert(
			list,
			{ kind = kind, source = source, mult = mult, stack = stack, endsAt = endsAt }
		)
	end
end

-- A paid pass: multiplies after rounding (rule 3).
function Bonuses.AddPass(list: { Entry }, kind: Kind, source: string, mult: number)
	if isUsable(mult) then
		table.insert(list, {
			kind = kind,
			source = source,
			mult = mult,
			stack = "multiply",
			afterRounding = true,
		})
	end
end

function Bonuses.PartyCoinBonus(friendCount: number): number
	return if friendCount >= Config.Party.MinFriends then Config.Party.HelperCoinBonus else 0
end

-- Yum Combo: +1% mass per stack, up to +50%.
function Bonuses.ComboMultiplier(combo: number): number
	return 1 + math.min(combo * Config.YumComboMassPerStack, Config.YumComboMaxBonus)
end

-- Combines the entries of one kind. When `now` is given, entries with endsAt <= now are skipped.
function Bonuses.Resolve(kind: Kind, entries: { Entry }, now: number?): Result
	local multiply, addSum, passes, slowDown = 1, 0, 1, 1
	local active: { Entry } = {}
	for _, entry in entries do
		local expired = now ~= nil and entry.endsAt ~= nil and entry.endsAt <= now
		if entry.kind == kind and not expired and isUsable(entry.mult) then
			table.insert(active, entry)
			if entry.mult < 1 then
				slowDown *= entry.mult
			elseif entry.afterRounding then
				passes *= entry.mult
			elseif entry.stack == "add" then
				addSum += entry.mult - 1
			else
				multiply *= entry.mult
			end
		end
	end
	local cap = capFor(kind)
	local stacked = multiply * (1 + addSum)
	if kind == "growth" then
		stacked *= slowDown * passes
		slowDown, passes = 1, 1
	end
	-- Coin and POP passes multiply the rounded payout (rule 3).
	local beforeRounding = math.min(stacked, cap)
	return {
		kind = kind,
		total = beforeRounding * passes * slowDown,
		uncapped = stacked * passes,
		cap = cap,
		capped = stacked > cap,
		beforeRounding = beforeRounding,
		afterRounding = passes,
		slowDown = slowDown,
		entries = active,
	}
end

function Bonuses.Growth(entries: { Entry }, now: number?): number
	return Bonuses.Resolve("growth", entries, now).total
end

function Bonuses.Coins(entries: { Entry }, now: number?): number
	return Bonuses.Resolve("coins", entries, now).total
end

function Bonuses.Pop(entries: { Entry }, now: number?): number
	return Bonuses.Resolve("pop", entries, now).total
end

-- Mass for one throw. Mass is not rounded.
function Bonuses.ApplyGrowth(baseMass: number, entries: { Entry }, now: number?): number
	return baseMass * Bonuses.Growth(entries, now)
end

-- Coins for one throw. `share` is the helper share (1 on your own blob, 0.5 or 0.75 when
-- helping). The cap limits the multiplier (not the payout); base x capped multiplier x share
-- is rounded once, then the passes multiply that whole number, so Double Coins pays exactly 2x.
function Bonuses.ApplyCoins(
	baseCoins: number,
	share: number,
	entries: { Entry },
	now: number?
): number
	local result = Bonuses.Resolve("coins", entries, now)
	local coins = math.round(baseCoins * result.beforeRounding * share) * result.afterRounding
	return math.floor(coins * result.slowDown)
end

-- Coins for a POP. The base is the tier payout; the mutation is one of the entries. The floor
-- happens once, after the mutation and the other multipliers (a Green Sparkly POP with four
-- Big Bangs pays 225; the old per-step floors paid 224).
function Bonuses.ApplyPop(basePayout: number, entries: { Entry }, now: number?): number
	local result = Bonuses.Resolve("pop", entries, now)
	local payout = math.floor(basePayout * result.beforeRounding) * result.afterRounding
	return math.floor(payout * result.slowDown)
end

-- Twin POP pays Config.TwinPopBonus of the POP payout from the multiply entries only
-- (progression and passes). One-shot items such as Star Sprinkles double only your own POP.
function Bonuses.TwinPop(basePayout: number, entries: { Entry }, now: number?): number
	local kept: { Entry } = {}
	for _, entry in entries do
		if entry.stack == "multiply" then
			table.insert(kept, entry)
		end
	end
	return math.floor(Bonuses.ApplyPop(basePayout, kept, now) * Config.TwinPopBonus)
end

-- "4", "1.25", "3.5": up to two decimals, no trailing zeros.
function Bonuses.FormatMult(mult: number): string
	local text = string.format("%.2f", mult)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

local function effectText(entry: Entry): string
	local kindName = if entry.kind == "pop" then "POP" else string.lower(KIND_NAMES[entry.kind])
	if entry.stack == "add" and entry.mult > 1 then
		return string.format("+%d%% %s", math.round((entry.mult - 1) * 100), kindName)
	end
	return string.format("×%s %s", Bonuses.FormatMult(entry.mult), kindName)
end

-- The read-only breakdown the server publishes for the HUD chip.
function Bonuses.Summarize(entries: { Entry }, now: number?): Summary
	local items: { SummaryItem } = {}
	local byName: { [string]: SummaryItem } = {}
	local totals: { [Kind]: number } = {}
	for _, kind in KIND_ORDER do
		local result = Bonuses.Resolve(kind, entries, now)
		totals[kind] = math.round(result.total * 100) / 100
		for _, entry in result.entries do
			local item = byName[entry.source]
			if item then
				item.effect ..= " · " .. effectText(entry)
			else
				item = { name = entry.source, effect = effectText(entry) }
				byName[entry.source] = item
				table.insert(items, item)
			end
		end
	end
	return { growth = totals.growth, coins = totals.coins, pop = totals.pop, items = items }
end

-- "Growth ×4 · Coins ×2". Kinds at ×1 are left out; "" when nothing is active.
function Bonuses.Label(summary: Summary): string
	local parts: { string } = {}
	for _, kind in KIND_ORDER do
		local total = summary[kind]
		if total ~= 1 then
			table.insert(parts, KIND_NAMES[kind] .. " ×" .. Bonuses.FormatMult(total))
		end
	end
	return table.concat(parts, " · ")
end

-- Validates a decoded BoostsJson value on the client. Returns nil for anything malformed.
function Bonuses.ReadSummary(value: any): Summary?
	if typeof(value) ~= "table" or typeof(value.items) ~= "table" then
		return nil
	end
	for _, kind in KIND_ORDER do
		local total = value[kind]
		if typeof(total) ~= "number" or total ~= total or total < 0 then
			return nil
		end
	end
	local items: { SummaryItem } = {}
	for _, item in value.items do
		if
			typeof(item) == "table"
			and typeof(item.name) == "string"
			and typeof(item.effect) == "string"
		then
			table.insert(items, { name = item.name, effect = item.effect })
		end
	end
	return { growth = value.growth, coins = value.coins, pop = value.pop, items = items }
end

return table.freeze(Bonuses)
