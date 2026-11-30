--!strict
-- New Year Blob Drop date check. `now` is a UTC Unix time (os.time() or GetServerTimeNow()).
-- The Pacific date comes from Schedule, so DST and the UTC/Pacific boundary are handled there.

local Config = require(script.Parent.Config)
local Schedule = require(script.Parent.Schedule)

local SECONDS_PER_DAY = 24 * 60 * 60

local NewYearMath = {}

function NewYearMath.IsNewYearDay(now: number): boolean
	local pacificDays = (now + Schedule.PacificOffsetSeconds(now)) // SECONDS_PER_DAY
	local _, month, day = Schedule.CivilFromDays(pacificDays)
	return month == Config.NewYear.Month and day == Config.NewYear.Day
end

-- Multiplier for the Daily gift coins right now: 1 on a normal day.
function NewYearMath.GiftMultiplier(now: number): number
	return if NewYearMath.IsNewYearDay(now) then Config.NewYear.DailyGiftMultiplier else 1
end

return table.freeze(NewYearMath)
