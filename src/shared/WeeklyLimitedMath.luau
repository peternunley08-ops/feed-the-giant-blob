--!strict
-- Weekly Limited Blob math: which Wardrobe item is "Limited this week", and the weekly POP count.
-- A week runs from one weekly UpdateTime slot (Saturday 9 AM Pacific) to the next.

local Schedule = require(script.Parent.Schedule)

local SECONDS_PER_WEEK = 7 * 24 * 60 * 60

local WeeklyLimitedMath = {}

-- A number that is the same for every moment of a week and goes up by 1 each week. The slot
-- that ends the week is a Saturday, so dividing by whole weeks since the (Thursday) Unix
-- epoch never splits a week, even when the slot moves an hour for daylight saving.
function WeeklyLimitedMath.WeekId(now: number, weekly: Schedule.Weekly): number
	return Schedule.NextWeekly(now, weekly) // SECONDS_PER_WEEK
end

function WeeklyLimitedMath.ItemFor(weekId: number, rotation: { string }): string
	return rotation[weekId % #rotation + 1]
end

-- The saved count only counts for the week it was saved in; a new week starts again at 0.
function WeeklyLimitedMath.PopsThisWeek(
	savedWeek: number,
	savedPops: number,
	weekId: number
): number
	return if savedWeek == weekId then savedPops else 0
end

-- shortcut: the wording is fixed to Saturday 9 AM PT; update it if Config.LiveOps.UpdateTime moves.
function WeeklyLimitedMath.Label(name: string, pops: number, needed: number, owned: boolean): string
	if owned or pops >= needed then
		return `Limited this week: {name} - yours! Ends Saturday 9am PT`
	end
	return `Limited this week: {name} - POP {pops}/{needed} to get it. Ends Saturday 9am PT`
end

return table.freeze(WeeklyLimitedMath)
