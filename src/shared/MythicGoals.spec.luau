--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["MythicGoals.spec"])()

local Config = require(script.Parent.Config)
local MythicGoals = require(script.Parent.MythicGoals)

local function dueIds(data: any): { [string]: boolean }
	local ids = {}
	for _, goal in MythicGoals.Due(data) do
		ids[goal.BabyId] = true
	end
	return ids
end

return function()
	-- Every Mythic baby has exactly one goal, and every goal pays a Mythic baby.
	local mythic: { string } = {}
	for _, rarity in Config.BabyRarities do
		if rarity.Id == "Mythic" then
			mythic = rarity.Babies
			assert(rarity.Odds == 0, "Mythic must never come from an egg")
		end
	end
	assert(#Config.MythicGoals == #mythic, "one goal per Mythic baby")
	for _, goal in Config.MythicGoals do
		assert(table.find(mythic, goal.BabyId), goal.BabyId .. " is not a Mythic baby")
	end
	local shards = 0
	for _, area in Config.HomeAreas.List do
		shards += if area.Shard then 1 else 0
	end
	for _, goal in Config.MythicGoals do
		if goal.Stat == "HubAreas" then
			assert(goal.Need == shards, "Gloopstar Jr needs every hub area")
		end
	end

	-- Save migration: an old save has none of the new fields and owes nothing.
	assert(next(dueIds({})) == nil, "empty save owes nothing")
	assert(next(dueIds({ BigBangs = 2, Babies = {} })) == nil, "2 Big Bangs is not 3")

	-- Old players who already did the work get paid on load, once.
	assert(dueIds({ BigBangs = 3 })["Bitty Bang"], "3rd Big Bang pays Bitty Bang")
	assert(
		not dueIds({ BigBangs = 5, MythicEarned = { ["Bitty Bang"] = true } })["Bitty Bang"],
		"paid goals are not paid again"
	)
	assert(dueIds({ GloopHelps = 10 })["Greatling"], "10 Great Gloop helps pay Greatling")

	-- Hub areas: only the four shard areas count, each once.
	local done = { NotAnArea = true }
	for _, area in Config.HomeAreas.List do
		if area.Shard then
			assert(not dueIds({ HubAreasDone = done })["Gloopstar Jr"], "not every area yet")
			done[area.Id] = true
		end
	end
	assert(dueIds({ HubAreasDone = done })["Gloopstar Jr"], "all hub areas pay Gloopstar Jr")

	-- Species: copies of one species count once.
	local babies = {}
	for i = 1, 60 do
		table.insert(babies, { BabyId = "Same", InstanceId = tostring(i) })
	end
	assert(MythicGoals.Stats({ Babies = babies }).Species == 1, "copies count once")
	for i = 1, 49 do
		babies[i] = { BabyId = "Kind" .. i, InstanceId = tostring(i) }
	end
	assert(dueIds({ Babies = babies })["Everbloom"], "50 species pay Everbloom")
end
