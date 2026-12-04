--!strict
-- Pure math for the Daily Task Board (issue #298): UTC day rollover, deterministic task
-- selection, save sanitization, reward readiness, and active-goal tracker selection.

local Config = require(script.Parent.Config)
local DailyMath = require(script.Parent.DailyMath)
local Schedule = require(script.Parent.Schedule)

export type TaskDef = {
	Id: string,
	Kind: string,
	Title: string,
	Goal: string,
	Target: number,
	Coins: number,
}

export type ChainStep = TaskDef & { Egg: boolean }

export type TaskState = {
	Day: number,
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
	BonusClaimed: boolean,
	Visited: { [string]: boolean },
}

local SECONDS_PER_DAY = 86400
local TaskBoardMath = {}

function TaskBoardMath.DayId(now: number): number
	if typeof(now) ~= "number" or now ~= now or math.abs(now) == math.huge then
		return 0
	end
	return math.floor(now) // SECONDS_PER_DAY
end

function TaskBoardMath.ResetAt(dayId: number): number
	return (math.floor(dayId) + 1) * SECONDS_PER_DAY
end

function TaskBoardMath.SecondsUntilReset(now: number): number
	local safeNow = if typeof(now) == "number"
			and now == now
			and math.abs(now) < math.huge
		then now
		else 0
	return math.max(1, TaskBoardMath.ResetAt(TaskBoardMath.DayId(safeNow)) - safeNow)
end

-- Deterministic shuffle of pool indices from dayId so every player gets the same 3 distinct tasks
-- for a given UTC day without relying on mutable RNG state.
function TaskBoardMath.PickTasks(dayId: number, pool: { TaskDef }?, count: number?): { TaskDef }
	local source: { TaskDef } = pool or (Config.TaskBoard.Pool :: any)
	local wanted = math.min(count or Config.TaskBoard.Count, #source)
	local indices: { number } = {}
	for i = 1, #source do
		indices[i] = i
	end
	local seed = (math.abs(math.floor(dayId)) * 1103515245 + 12345) % 2147483648
	for i = #indices, 2, -1 do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local j = (seed % i) + 1
		indices[i], indices[j] = indices[j], indices[i]
	end
	local picked: { TaskDef } = {}
	for i = 1, wanted do
		picked[i] = source[indices[i]]
	end
	return picked
end

function TaskBoardMath.EmptyState(dayId: number): TaskState
	return {
		Day = dayId,
		Progress = {},
		Claimed = {},
		BonusClaimed = false,
		Visited = {},
	}
end

-- Normalizes old/missing/corrupted saves and resets progress cleanly on a new UTC day.
function TaskBoardMath.SanitizeState(raw: any, now: number, pool: { TaskDef }?): TaskState
	local today = TaskBoardMath.DayId(now)
	if typeof(raw) ~= "table" or raw.Day ~= today then
		return TaskBoardMath.EmptyState(today)
	end
	local tasks = TaskBoardMath.PickTasks(today, pool)
	local state = TaskBoardMath.EmptyState(today)
	local rawProgress = if typeof(raw.Progress) == "table" then raw.Progress else nil
	local rawClaimed = if typeof(raw.Claimed) == "table" then raw.Claimed else nil
	for _, def in tasks do
		local value = if rawProgress then rawProgress[def.Id] else nil
		if typeof(value) == "number" and value == value and value > 0 and value < math.huge then
			state.Progress[def.Id] = math.clamp(math.floor(value), 0, def.Target)
		end
		if rawClaimed and rawClaimed[def.Id] == true then
			state.Claimed[def.Id] = true
		end
	end
	state.BonusClaimed = raw.BonusClaimed == true
	if typeof(raw.Visited) == "table" then
		local count = 0
		for key, value in raw.Visited do
			if typeof(key) == "string" and #key <= 16 and value == true then
				state.Visited[key] = true
				count += 1
				if count >= 32 then
					break
				end
			end
		end
	end
	return state
end

function TaskBoardMath.ProgressOf(state: TaskState, def: TaskDef): number
	return math.clamp(state.Progress[def.Id] or 0, 0, def.Target)
end

function TaskBoardMath.IsTaskDone(state: TaskState, def: TaskDef): boolean
	return TaskBoardMath.ProgressOf(state, def) >= def.Target
end

function TaskBoardMath.IsTaskReady(state: TaskState, def: TaskDef): boolean
	return TaskBoardMath.IsTaskDone(state, def) and state.Claimed[def.Id] ~= true
end

function TaskBoardMath.DoneCount(tasks: { TaskDef }, state: TaskState): number
	local done = 0
	for _, def in tasks do
		if TaskBoardMath.IsTaskDone(state, def) then
			done += 1
		end
	end
	return done
end

function TaskBoardMath.CanClaimBonus(tasks: { TaskDef }, state: TaskState): boolean
	return #tasks > 0 and not state.BonusClaimed and TaskBoardMath.DoneCount(tasks, state) == #tasks
end

function TaskBoardMath.RewardCoins(def: TaskDef, tier: number): number
	return DailyMath.ScaledReward(def.Coins, tier)
end

-- Picks which task sits in the top-centre goal tracker: any claim-ready task first,
-- otherwise the first incomplete task. Nil when all tasks are claimed.
function TaskBoardMath.ActiveTaskIndex(tasks: { TaskDef }, state: TaskState): number?
	for index, def in tasks do
		if TaskBoardMath.IsTaskReady(state, def) then
			return index
		end
	end
	for index, def in tasks do
		if not TaskBoardMath.IsTaskDone(state, def) then
			return index
		end
	end
	return nil
end

-- Starter chain (issue #363). Saved step 0 (or junk) means unresolved: a save that has POPped
-- skips the chain, a brand-new one starts at step 1. #steps + 1 means the chain is done.
function TaskBoardMath.ResolveChainStep(saved: any, pops: number, steps: { ChainStep }?): number
	local count = #(steps or Config.TaskBoard.Starter)
	if typeof(saved) == "number" and saved >= 1 and saved < math.huge then
		return math.min(math.floor(saved), count + 1)
	end
	return if pops > 0 then count + 1 else 1
end

function TaskBoardMath.ChainStepDef(step: number, steps: { ChainStep }?): ChainStep?
	return (steps or Config.TaskBoard.Starter :: any)[step]
end

-- New progress on the current step after `amount` of `kind`, and whether the step is now done.
function TaskBoardMath.AddChainProgress(
	def: ChainStep?,
	progress: number,
	kind: string,
	amount: number
): (number, boolean)
	if not def or def.Kind ~= kind or amount <= 0 then
		return progress, false
	end
	local after = math.clamp(progress + math.floor(amount), 0, def.Target)
	return after, after >= def.Target
end

function TaskBoardMath.FormatReset(seconds: number): string
	local text = Schedule.FormatCountdown(seconds)
	return if text then "Resets in " .. text else "Resetting..."
end

return table.freeze(TaskBoardMath)
