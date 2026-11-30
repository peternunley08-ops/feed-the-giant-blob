--!strict
-- Pure lookup and weighted roll helpers for POP Mutations (M11).

local Config = require(script.Parent.Config)

export type MutationDef = {
	Id: string,
	Odds: number,
	PayoutMultiplier: number,
}

local FALLBACK_MUTATION: MutationDef = table.freeze({
	Id = "None",
	Odds = 0,
	PayoutMultiplier = 1,
})

local byId: { [string]: MutationDef } = {}
for _, entry in Config.Mutations do
	byId[entry.Id] = entry
end

local MutationMath = {}

function MutationMath.Get(id: string): MutationDef
	if typeof(id) == "string" and byId[id] then
		return byId[id]
	end
	return byId["None"] or FALLBACK_MUTATION
end

function MutationMath.IsValid(id: string): boolean
	return typeof(id) == "string" and byId[id] ~= nil
end

function MutationMath.PayoutMultiplier(id: string): number
	return MutationMath.Get(id).PayoutMultiplier
end

function MutationMath.DexKey(tier: number, mutationId: string): string
	return string.format("%d:%s", tier, mutationId)
end

local function pickWeighted(rng: Random, excludeNone: boolean): string?
	local totalWeight = 0
	for _, entry in Config.Mutations do
		if entry.Odds > 0 and (not excludeNone or entry.Id ~= "None") then
			totalWeight += entry.Odds
		end
	end
	if totalWeight <= 0 then
		return nil
	end

	local target = rng:NextNumber(0, totalWeight)
	local cumulative = 0
	local lastId: string? = nil
	for _, entry in Config.Mutations do
		if entry.Odds > 0 and (not excludeNone or entry.Id ~= "None") then
			cumulative += entry.Odds
			lastId = entry.Id
			if target < cumulative then
				return entry.Id
			end
		end
	end
	return lastId
end

function MutationMath.Roll(rng: Random, luckyMeter: number, forced: boolean?): string
	-- Day 7 sets `forced` so the next POP uses the same no-None roll as the Lucky Meter.
	local pity = typeof(luckyMeter) == "number"
		and luckyMeter == luckyMeter
		and luckyMeter >= Config.LuckyMeterPops
	if pity or forced == true then
		local guaranteed = pickWeighted(rng, true)
		if guaranteed then
			return guaranteed
		end
	end
	return pickWeighted(rng, false) or "None"
end

return table.freeze(MutationMath)
