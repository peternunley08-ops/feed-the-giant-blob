--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["TaskBoardMath.spec"])()

local Config = require(script.Parent.Config)
local TaskBoardMath = require(script.Parent.TaskBoardMath)

return function(): number
	local day1 = 20000 * 86400 + 3600
	local day2 = 20001 * 86400 + 10

	-- PickTasks is deterministic for the same day and returns 3 unique tasks.
	local a = TaskBoardMath.PickTasks(20000)
	local b = TaskBoardMath.PickTasks(20000)
	assert(#a == Config.TaskBoard.Count, "Should pick Count tasks")
	local seen: { [string]: boolean } = {}
	for i, def in a do
		assert(def.Id == b[i].Id, "Same day must pick same tasks")
		assert(not seen[def.Id], "Picked tasks must be distinct")
		seen[def.Id] = true
	end

	-- Old/missing profile loads with clean defaults.
	local fresh = TaskBoardMath.SanitizeState(nil, day1)
	assert(fresh.Day == 20000 and not fresh.BonusClaimed, "Old profile starts fresh for today")
	assert(TaskBoardMath.ActiveTaskIndex(a, fresh) == 1, "Starts tracking first task")
	assert(not TaskBoardMath.CanClaimBonus(a, fresh), "Cannot claim bonus before finishing tasks")

	-- Progress clamps to target; ActiveTaskIndex prioritizes ready-to-claim, then advances.
	local saved = TaskBoardMath.SanitizeState({
		Day = 20000,
		Progress = { [a[1].Id] = a[1].Target + 99, [a[2].Id] = 1 },
		Claimed = { [a[1].Id] = false },
		BonusClaimed = false,
		Visited = { ["2"] = true },
	}, day1)
	assert(TaskBoardMath.ProgressOf(saved, a[1]) == a[1].Target, "Progress clamps at target")
	assert(TaskBoardMath.IsTaskReady(saved, a[1]), "Completed unclaimed task is ready")
	assert(TaskBoardMath.ActiveTaskIndex(a, saved) == 1, "Tracker highlights claimable task")

	saved.Claimed[a[1].Id] = true
	assert(not TaskBoardMath.IsTaskReady(saved, a[1]), "Claimed task cannot be claimed twice")
	assert(TaskBoardMath.ActiveTaskIndex(a, saved) == 2, "Tracker advances to next task")

	-- Finishing all 3 unlocks the free egg bonus, once only.
	saved.Progress[a[2].Id] = a[2].Target
	saved.Progress[a[3].Id] = a[3].Target
	assert(TaskBoardMath.CanClaimBonus(a, saved), "All 3 done unlocks bonus egg")
	saved.BonusClaimed = true
	assert(not TaskBoardMath.CanClaimBonus(a, saved), "Bonus egg cannot be claimed twice")

	-- Next UTC day wipes yesterday's progress and claims.
	local rolled = TaskBoardMath.SanitizeState(saved, day2)
	assert(rolled.Day == 20001 and not rolled.BonusClaimed, "New day resets bonus")
	assert(next(rolled.Progress) == nil and next(rolled.Claimed) == nil, "New day resets tasks")

	-- Real reset timer stays within 1..86400 seconds.
	local secs = TaskBoardMath.SecondsUntilReset(day1)
	assert(secs == 86400 - 3600, "Reset timer matches real UTC midnight")
	assert(TaskBoardMath.FormatReset(secs) == "Resets in 23h 0m 0s", "Reset timer formats cleanly")

	-- Starter chain: new saves start at step 1, old saves with POPs skip it, junk is safe.
	local steps = Config.TaskBoard.Starter :: any
	local doneStep = #steps + 1
	assert(TaskBoardMath.ResolveChainStep(0, 0) == 1, "New save starts the chain")
	assert(TaskBoardMath.ResolveChainStep(0, 12) == doneStep, "Old save with POPs skips the chain")
	assert(TaskBoardMath.ResolveChainStep(3, 12) == 3, "Saved step is kept")
	assert(TaskBoardMath.ResolveChainStep(999, 0) == doneStep, "Step past the end clamps to done")
	assert(TaskBoardMath.ResolveChainStep("x", 0) == 1, "Junk step resolves safely")
	assert(TaskBoardMath.ChainStepDef(doneStep) == nil, "Finished chain has no current step")

	-- Progress only counts the step's own kind, clamps at its target, and reports completion.
	local first = assert(TaskBoardMath.ChainStepDef(1))
	local p1, done1 = TaskBoardMath.AddChainProgress(first, 0, "not-a-kind", 5)
	assert(p1 == 0 and not done1, "Other kinds do not count")
	local p2, done2 = TaskBoardMath.AddChainProgress(first, 0, first.Kind, 1)
	assert(p2 == 1 and done2 == (first.Target <= 1), "Matching kind counts")
	local p3, done3 = TaskBoardMath.AddChainProgress(first, 0, first.Kind, first.Target + 50)
	assert(p3 == first.Target and done3, "Progress clamps and completes the step")
	local p4, done4 = TaskBoardMath.AddChainProgress(nil, 0, first.Kind, 1)
	assert(p4 == 0 and not done4, "Finished chain ignores progress")

	print("TaskBoardMath.spec: 7 passed")
	return 7
end
