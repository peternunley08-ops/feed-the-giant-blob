--!strict
-- Pure logic for Today's 3 Snack Jobs: the Pacific day, which jobs a player gets, and progress.
-- Nothing here reads the clock or saves anything, so the spec can test any date.

local Schedule = require(script.Parent.Schedule)

local SECONDS_PER_DAY = 24 * 60 * 60
-- Fixed LCG constants (Numerical Recipes). They must never change, or everyone's jobs reshuffle.
-- 2^32 * the multiplier stays under 2^53, so the math is exact in a double.
local LCG_MULTIPLIER = 1664525
local LCG_INCREMENT = 1013904223
local LCG_MODULUS = 2 ^ 32
local DAY_SEED_STEP = 7919
local HIGH_BITS = 65536 -- the low bits of an LCG repeat quickly; use the high ones

export type Job = { Id: string, Kind: string, Target: number, Text: string }

local DailyJobsMath = {}

-- Whole Pacific days since 1970-01-01 for a UTC Unix time; DST is handled by Schedule.
function DailyJobsMath.PacificDay(now: number): number
	return (now + Schedule.PacificOffsetSeconds(now)) // SECONDS_PER_DAY
end

-- `count` jobs for this day and player, never two of the same Kind. Same inputs, same jobs.
function DailyJobsMath.Pick(pool: { Job }, day: number, userId: number, count: number): { Job }
	local order: { number } = {}
	for index = 1, #pool do
		order[index] = index
	end
	local state = (day * DAY_SEED_STEP + userId) % LCG_MODULUS
	for index = #order, 2, -1 do
		state = (state * LCG_MULTIPLIER + LCG_INCREMENT) % LCG_MODULUS
		local swap = state // HIGH_BITS % index + 1
		order[index], order[swap] = order[swap], order[index]
	end
	local picked: { Job } = {}
	local usedKinds: { [string]: boolean } = {}
	for _, index in order do
		local job = pool[index]
		if #picked < count and not usedKinds[job.Kind] then
			usedKinds[job.Kind] = true
			table.insert(picked, job)
		end
	end
	return picked
end

-- Adds `amount` to every job of this kind, capped at its Target. Returns the new progress and
-- the positions of the jobs this call finished. The input table is not changed.
function DailyJobsMath.Advance(
	jobs: { Job },
	progress: { number },
	kind: string,
	amount: number
): ({ number }, { number })
	local nextProgress = table.clone(progress)
	local finished: { number } = {}
	for index, job in jobs do
		local before = progress[index] or 0
		if job.Kind == kind and before < job.Target then
			nextProgress[index] = math.min(job.Target, before + amount)
			if nextProgress[index] >= job.Target then
				table.insert(finished, index)
			end
		end
	end
	return nextProgress, finished
end

function DailyJobsMath.CountDone(jobs: { Job }, progress: { number }): number
	local done = 0
	for index, job in jobs do
		if (progress[index] or 0) >= job.Target then
			done += 1
		end
	end
	return done
end

function DailyJobsMath.AllDone(jobs: { Job }, progress: { number }): boolean
	return #jobs > 0 and DailyJobsMath.CountDone(jobs, progress) == #jobs
end

return table.freeze(DailyJobsMath)
