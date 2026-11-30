--!strict
-- Daily Pacific-time windows for Mega POP Hour. Pure math: pass os.time() or
-- workspace:GetServerTimeNow(); never read the clock here.

local Schedule = require(script.Parent.Schedule)

local SECONDS_PER_MINUTE = 60
local SECONDS_PER_HOUR = 60 * SECONDS_PER_MINUTE
local SECONDS_PER_DAY = 24 * SECONDS_PER_HOUR

export type DailyStart = { Hour: number, Minute: number }

local MegaPopHourSchedule = {}

local function windowForPacificDay(
	days: number,
	start: DailyStart,
	minutes: number
): (number, number)
	local year, month, day = Schedule.CivilFromDays(days)
	local opens = Schedule.PacificToUtc(year, month, day, start.Hour, start.Minute)
	return opens, opens + minutes * SECONDS_PER_MINUTE
end

-- The window that contains `now`, or the next one if `now` is outside every window.
-- `timeShift` is added to `now` first (Studio hook in Config.MegaPopHour.TimeOffsetSeconds).
function MegaPopHourSchedule.Window(
	now: number,
	start: DailyStart,
	minutes: number,
	timeShift: number
): (number, number)
	local t = now + timeShift
	local offset = Schedule.PacificOffsetSeconds(t)
	local localDays = (t + offset) // SECONDS_PER_DAY
	local opens, closes = windowForPacificDay(localDays, start, minutes)
	if t >= opens and t < closes then
		return opens, closes
	end
	local prevOpens, prevCloses = windowForPacificDay(localDays - 1, start, minutes)
	if t >= prevOpens and t < prevCloses then
		return prevOpens, prevCloses
	end
	if t < opens then
		return opens, closes
	end
	return windowForPacificDay(localDays + 1, start, minutes)
end

function MegaPopHourSchedule.IsActive(
	now: number,
	start: DailyStart,
	minutes: number,
	timeShift: number
): boolean
	local t = now + timeShift
	local opens, closes = MegaPopHourSchedule.Window(now, start, minutes, timeShift)
	return t >= opens and t < closes
end

function MegaPopHourSchedule.SecondsUntilOpen(
	now: number,
	start: DailyStart,
	minutes: number,
	timeShift: number
): number
	local t = now + timeShift
	local opens, closes = MegaPopHourSchedule.Window(now, start, minutes, timeShift)
	if t >= opens and t < closes then
		return 0
	end
	if t < opens then
		return opens - t
	end
	return opens - t
end

return table.freeze(MegaPopHourSchedule)
