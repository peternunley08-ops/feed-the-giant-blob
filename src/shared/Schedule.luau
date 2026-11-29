--!strict
--[[
Schedule: pure time math for LiveOps. Every function takes the current time as a UTC Unix
timestamp (os.time() or workspace:GetServerTimeNow()) and never reads the clock itself,
so the spec module can test any date.

Pacific time and daylight saving:
- The US rule since 2007: daylight time starts on the second Sunday of March at 2:00 AM
  local (10:00 UTC) and ends on the first Sunday of November at 2:00 AM local (09:00 UTC).
- Standard time is UTC-8 and daylight time is UTC-7.
- If the rule ever changes, edit DST_START and DST_END below; nothing else changes.

Weekdays use Roblox's os.date("*t").wday numbering: 1 = Sunday ... 7 = Saturday.
]]

local SECONDS_PER_MINUTE = 60
local SECONDS_PER_HOUR = 60 * SECONDS_PER_MINUTE
local SECONDS_PER_DAY = 24 * SECONDS_PER_HOUR
local DAYS_PER_WEEK = 7
-- 1 January 1970 was a Thursday (wday 5).
local EPOCH_WDAY = 5

local STANDARD_OFFSET_HOURS = -8
local DAYLIGHT_OFFSET_HOURS = -7
-- Month, which Sunday of that month (1 = first), and the UTC hour of the switch.
local DST_START = { month = 3, sunday = 2, utcHour = 10 }
local DST_END = { month = 11, sunday = 1, utcHour = 9 }

export type Weekly = { Weekday: number, Hour: number, Minute: number }
export type Date = { Year: number, Month: number, Day: number }

local Schedule = {}

-- Days since 1970-01-01 for a Gregorian date (Howard Hinnant's days_from_civil).
function Schedule.DaysFromCivil(year: number, month: number, day: number): number
	local y = if month <= 2 then year - 1 else year
	local era = y // 400
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = (153 * mp + 2) // 5 + day - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end

function Schedule.CivilFromDays(days: number): (number, number, number)
	local z = days + 719468
	local era = z // 146097
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local day = doy - (153 * mp + 2) // 5 + 1
	local month = if mp < 10 then mp + 3 else mp - 9
	local year = yoe + era * 400 + (if month <= 2 then 1 else 0)
	return year, month, day
end

-- 1 = Sunday ... 7 = Saturday.
function Schedule.WeekdayOfDays(days: number): number
	return (days + EPOCH_WDAY - 1) % DAYS_PER_WEEK + 1
end

local function nthSunday(year: number, month: number, n: number): number
	local first = Schedule.DaysFromCivil(year, month, 1)
	local untilSunday = (DAYS_PER_WEEK - (Schedule.WeekdayOfDays(first) - 1)) % DAYS_PER_WEEK
	return first + untilSunday + (n - 1) * DAYS_PER_WEEK
end

local function switchAt(year: number, rule: { month: number, sunday: number, utcHour: number })
	return nthSunday(year, rule.month, rule.sunday) * SECONDS_PER_DAY
		+ rule.utcHour * SECONDS_PER_HOUR
end

function Schedule.IsPacificDaylight(utc: number): boolean
	local year = Schedule.CivilFromDays(utc // SECONDS_PER_DAY)
	return utc >= switchAt(year, DST_START) and utc < switchAt(year, DST_END)
end

function Schedule.PacificOffsetSeconds(utc: number): number
	local hours = if Schedule.IsPacificDaylight(utc)
		then DAYLIGHT_OFFSET_HOURS
		else STANDARD_OFFSET_HOURS
	return hours * SECONDS_PER_HOUR
end

-- A Pacific wall-clock time to UTC. Keep LiveOps times away from 1-3 AM on the switch
-- Sundays, where a wall-clock time can be missing or happen twice.
function Schedule.PacificToUtc(
	year: number,
	month: number,
	day: number,
	hour: number,
	minute: number
): number
	local wall = Schedule.DaysFromCivil(year, month, day) * SECONDS_PER_DAY
		+ hour * SECONDS_PER_HOUR
		+ minute * SECONDS_PER_MINUTE
	local guess = wall - STANDARD_OFFSET_HOURS * SECONDS_PER_HOUR
	return wall - Schedule.PacificOffsetSeconds(guess)
end

-- The first weekly Pacific slot strictly after `after`.
function Schedule.NextWeekly(after: number, weekly: Weekly): number
	local localDays = (after + Schedule.PacificOffsetSeconds(after)) // SECONDS_PER_DAY
	local ahead = (weekly.Weekday - Schedule.WeekdayOfDays(localDays)) % DAYS_PER_WEEK
	-- This week's slot may already have passed today; then next week's is the answer.
	local slot = 0
	for week = 0, 1 do
		local year, month, day = Schedule.CivilFromDays(localDays + ahead + week * DAYS_PER_WEEK)
		slot = Schedule.PacificToUtc(year, month, day, weekly.Hour, weekly.Minute)
		if slot > after then
			break
		end
	end
	return slot
end

-- The Feast window that contains `now`, or else the next one: its start and end in UTC.
function Schedule.FeastWindow(now: number, start: Weekly, minutes: number): (number, number)
	local length = minutes * SECONDS_PER_MINUTE
	-- A window that opened less than `length` ago is still running.
	local opens = Schedule.NextWeekly(now - length, start)
	return opens, opens + length
end

function Schedule.IsFeastTime(now: number, start: Weekly, minutes: number): boolean
	local opens, closes = Schedule.FeastWindow(now, start, minutes)
	return now >= opens and now < closes
end

-- The next update is the first weekly slot after the release day ends. If no new build
-- ships by then, that time passes and the sign says "Update coming soon!".
function Schedule.NextUpdateAt(releasedOn: Date, weekly: Weekly): number
	local endOfDay =
		Schedule.PacificToUtc(releasedOn.Year, releasedOn.Month, releasedOn.Day, 23, 59)
	return Schedule.NextWeekly(endOfDay, weekly)
end

-- Repeating UTC slots (the Great Gloop): slots start at every `offset + k * every` seconds.
-- The start of the slot that contains `now` (the latest start at or before it).
function Schedule.SlotStart(now: number, every: number, offset: number): number
	return (now - offset) // every * every + offset
end

-- The first slot start strictly after `now`.
function Schedule.NextSlot(now: number, every: number, offset: number): number
	return Schedule.SlotStart(now, every, offset) + every
end

-- "2d 4h 12m 5s", dropping leading zero units. Returns nil once the time has passed.
function Schedule.FormatCountdown(seconds: number): string?
	if seconds ~= seconds or seconds <= 0 or seconds == math.huge then
		return nil
	end
	local whole = math.ceil(seconds)
	local d = whole // SECONDS_PER_DAY
	local h = whole % SECONDS_PER_DAY // SECONDS_PER_HOUR
	local m = whole % SECONDS_PER_HOUR // SECONDS_PER_MINUTE
	local s = whole % SECONDS_PER_MINUTE
	if d > 0 then
		return ("%dd %dh %dm %ds"):format(d, h, m, s)
	elseif h > 0 then
		return ("%dh %dm %ds"):format(h, m, s)
	elseif m > 0 then
		return ("%dm %ds"):format(m, s)
	end
	return ("%ds"):format(s)
end

-- Compares "major.minor.patch" strings: 1 if a is newer, -1 if older, 0 if the same.
-- Missing or non-numeric parts count as 0, so "" is older than any real version.
function Schedule.CompareVersions(a: string, b: string): number
	local partsA, partsB = string.split(a, "."), string.split(b, ".")
	for i = 1, math.max(#partsA, #partsB) do
		local x = tonumber(partsA[i]) or 0
		local y = tonumber(partsB[i]) or 0
		if x ~= y then
			return if x > y then 1 else -1
		end
	end
	return 0
end

return table.freeze(Schedule)
