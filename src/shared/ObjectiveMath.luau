--!strict
-- Dynamic objectives: a short ordered list of goals that always points at what to do next, so
-- a player is never left without a suggestion. Data-driven: each goal reads one named number
-- from the player's stats. The daily Task Board (TaskBoardMath) is separate; this guides
-- long-term progress and can feed the same tracker UI.

export type Objective = {
	Id: string,
	Metric: string, -- key in the stats table
	Target: number,
	Title: string,
	Hint: string,
}

export type Stats = { [string]: number }

local ObjectiveMath = {}

-- Priority order: earlier goals teach the loop, later ones open the world.
local OBJECTIVES: { Objective } = {
	{
		Id = "feed",
		Metric = "Feeds",
		Target = 10,
		Title = "Feed your Blob",
		Hint = "Hold the mouse to keep feeding.",
	},
	{
		Id = "pop",
		Metric = "Pops",
		Target = 1,
		Title = "POP your Blob",
		Hint = "Fill the meter, then step on the POP pad.",
	},
	{
		Id = "areas",
		Metric = "AreasVisited",
		Target = 4,
		Title = "Visit four home areas",
		Hint = "Follow the fingerposts.",
	},
	{
		Id = "blobs",
		Metric = "BlobsFound",
		Target = 5,
		Title = "Discover five Blobs",
		Hint = "Check the Blobdex for clues.",
	},
	{
		Id = "shards",
		Metric = "ShardsLit",
		Target = 4,
		Title = "Light the four Gloopstar shards",
		Hint = "One shard waits in each hub area.",
	},
	{
		Id = "tier",
		Metric = "Tier",
		Target = 5,
		Title = "Grow your Giant Blob to tier 5",
		Hint = "Keep feeding and POPping.",
	},
}

function ObjectiveMath.List(): { Objective }
	return OBJECTIVES
end

-- Returns (value, target), with value clamped to the target. A missing stat counts as 0.
function ObjectiveMath.Progress(objective: Objective, stats: Stats): (number, number)
	local value = stats[objective.Metric]
	if typeof(value) ~= "number" or value ~= value then
		value = 0
	end
	return math.clamp(value, 0, objective.Target), objective.Target
end

function ObjectiveMath.IsDone(objective: Objective, stats: Stats): boolean
	local value, target = ObjectiveMath.Progress(objective, stats)
	return value >= target
end

-- The first `limit` unfinished objectives in priority order (default 3).
function ObjectiveMath.Next(stats: Stats, limit: number?): { Objective }
	local picked: { Objective } = {}
	for _, objective in OBJECTIVES do
		if #picked >= (limit or 3) then
			break
		end
		if not ObjectiveMath.IsDone(objective, stats) then
			table.insert(picked, objective)
		end
	end
	return picked
end

return table.freeze(ObjectiveMath)
