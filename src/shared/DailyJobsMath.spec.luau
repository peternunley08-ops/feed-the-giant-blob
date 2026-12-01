--!strict
--[[
Tests for DailyJobsMath. No test runner is installed, so run this from the Studio command bar:

	require(game.ReplicatedStorage.Shared["DailyJobsMath.spec"])()

It prints "DailyJobsMath.spec: N passed" or errors on the first failure. Nothing requires it in
game code.
]]

local Config = require(script.Parent.Config)
local DailyJobsMath = require(script.Parent.DailyJobsMath)
local Schedule = require(script.Parent.Schedule)

local SETTINGS = Config.DailyJobs
local COUNT = SETTINGS.JobsPerDay
local SAMPLE_DAYS = 30

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function ids(jobs: { DailyJobsMath.Job }): string
	local list: { string } = {}
	for _, job in jobs do
		table.insert(list, job.Id)
	end
	return table.concat(list, ",")
end

local function countKeys(set: { [string]: boolean }): number
	local total = 0
	for _ in set do
		total += 1
	end
	return total
end

local function job(id: string, kind: string, target: number): DailyJobsMath.Job
	return { Id = id, Kind = kind, Target = target, Text = id }
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "Pacific day rolls over at Pacific midnight, winter and summer",
		run = function()
			for _, month in { 1, 7 } do
				local midnight = Schedule.PacificToUtc(2027, month, 1, 0, 0)
				eq(
					DailyJobsMath.PacificDay(midnight),
					DailyJobsMath.PacificDay(midnight - 1) + 1,
					"midnight, month " .. month
				)
				eq(
					DailyJobsMath.PacificDay(midnight + 86399),
					DailyJobsMath.PacificDay(midnight),
					"same day, month " .. month
				)
			end
		end,
	},
	{
		name = "pick is deterministic and valid",
		run = function()
			local first = DailyJobsMath.Pick(SETTINGS.Pool, 20000, 123456, COUNT)
			eq(ids(DailyJobsMath.Pick(SETTINGS.Pool, 20000, 123456, COUNT)), ids(first), "repeat")
			eq(#first, COUNT, "count")
			local kinds: { [string]: boolean } = {}
			for _, picked in first do
				eq(kinds[picked.Kind], nil, "duplicate kind " .. picked.Kind)
				kinds[picked.Kind] = true
			end
			-- Studio test players have negative UserIds; they must still get a full set.
			eq(#DailyJobsMath.Pick(SETTINGS.Pool, 20000, -1, COUNT), COUNT, "negative id")
		end,
	},
	{
		name = "jobs change across days and players",
		run = function()
			local byDay: { [string]: boolean } = {}
			local byPlayer: { [string]: boolean } = {}
			for offset = 0, SAMPLE_DAYS - 1 do
				byDay[ids(DailyJobsMath.Pick(SETTINGS.Pool, 20000 + offset, 42, COUNT))] = true
				byPlayer[ids(DailyJobsMath.Pick(SETTINGS.Pool, 20000, 42 + offset, COUNT))] = true
			end
			eq(countKeys(byDay) > 3, true, "different days differ")
			eq(countKeys(byPlayer) > 3, true, "different players differ")
		end,
	},
	{
		name = "pick with too few kinds returns what exists",
		run = function()
			local pool = { job("a", "Feed", 5), job("b", "Feed", 9) }
			eq(#DailyJobsMath.Pick(pool, 1, 1, 3), 1, "one kind only")
			eq(#DailyJobsMath.Pick({}, 1, 1, 3), 0, "empty pool")
		end,
	},
	{
		name = "advance caps at the target and reports a finish once",
		run = function()
			local jobs = { job("f", "Feed", 3), job("p", "Pop", 1), job("h", "Help", 5) }
			local progress, finished = DailyJobsMath.Advance(jobs, { 0, 0, 0 }, "Feed", 1)
			eq(progress[1], 1, "feed 1")
			eq(#finished, 0, "not done yet")
			progress, finished = DailyJobsMath.Advance(jobs, { 2, 0, 0 }, "Feed", 5)
			eq(progress[1], 3, "capped")
			eq(finished[1], 1, "finished job")
			progress, finished = DailyJobsMath.Advance(jobs, progress, "Feed", 1)
			eq(#finished, 0, "already done, no second finish")
			eq(progress[1], 3, "stays capped")
			eq(progress[2], 0, "other kinds untouched")
		end,
	},
	{
		name = "advance does not change its input",
		run = function()
			local jobs = { job("p", "Pop", 2) }
			local input = { 0 }
			DailyJobsMath.Advance(jobs, input, "Pop", 1)
			eq(input[1], 0, "input")
		end,
	},
	{
		name = "done checks",
		run = function()
			local jobs = { job("a", "Feed", 2), job("b", "Pop", 1) }
			eq(DailyJobsMath.CountDone(jobs, { 2, 0 }), 1, "one done")
			eq(DailyJobsMath.AllDone(jobs, { 2, 0 }), false, "not all")
			eq(DailyJobsMath.AllDone(jobs, { 2, 1 }), true, "all")
			eq(DailyJobsMath.AllDone({}, {}), false, "no jobs is not done")
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("DailyJobsMath.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("DailyJobsMath.spec: %d passed"):format(#CASES))
	return #CASES
end
