--!strict
-- Mythic goals (#361): what a save has done toward each free Mythic baby, and which goals are
-- reached but not yet paid. Reads any save shape, so old saves without the new fields count as 0.

local Config = require(script.Parent.Config)

export type Stats = { BigBangs: number, GloopHelps: number, HubAreas: number, Species: number }
export type Goal = { BabyId: string, Stat: string, Need: number }

local function shardArea(id: any): boolean
	for _, area in Config.HomeAreas.List do
		if area.Id == id and area.Shard then
			return true
		end
	end
	return false
end

local function number(value: any): number
	return if typeof(value) == "number" then value else 0
end

local MythicGoals = {}

function MythicGoals.Stats(data: any): Stats
	local areas = 0
	if typeof(data.HubAreasDone) == "table" then
		for id, done in data.HubAreasDone do
			if done == true and shardArea(id) then
				areas += 1
			end
		end
	end
	local species: { [string]: boolean } = {}
	local found = 0
	for _, baby in if typeof(data.Babies) == "table" then data.Babies else {} do
		local id = typeof(baby) == "table" and baby.BabyId
		if typeof(id) == "string" and not species[id] then
			species[id] = true
			found += 1
		end
	end
	return {
		BigBangs = number(data.BigBangs),
		GloopHelps = number(data.GloopHelps),
		HubAreas = areas,
		Species = found,
	}
end

-- Goals reached that this save has not been paid for yet.
function MythicGoals.Due(data: any): { Goal }
	local stats = MythicGoals.Stats(data) :: any
	local earned = if typeof(data.MythicEarned) == "table" then data.MythicEarned else {}
	local due = {}
	for _, goal in Config.MythicGoals do
		if stats[goal.Stat] >= goal.Need and earned[goal.BabyId] ~= true then
			table.insert(due, goal)
		end
	end
	return due
end

return table.freeze(MythicGoals)
