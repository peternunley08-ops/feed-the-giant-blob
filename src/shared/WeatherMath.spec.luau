--!strict
--[[
Party-popper schedule gap checks for WeatherMath. No test runner is installed, so run from
the Studio command bar:

	require(game.ReplicatedStorage.Shared["WeatherMath.spec"])()

It prints "WeatherMath.spec: N passed" or errors on the first failure.
]]

local Config = require(script.Parent.Config)
local WeatherMath = require(script.Parent.WeatherMath)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(condition: boolean, label: string)
	if not condition then
		error(label, 2)
	end
end

-- Config.WeatherOffsetSeconds = 300, WeatherEverySeconds = 600, WeatherSeconds = 60.
local NEXT_EVENT_START = Config.WeatherOffsetSeconds + Config.WeatherEverySeconds

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "popper schedule gap before the next event",
		run = function()
			local tight = NEXT_EVENT_START - 40
			local exact = NEXT_EVENT_START - Config.WeatherSeconds
			eq(WeatherMath.NextScheduledStart(tight), NEXT_EVENT_START, "next start")
			eq(WeatherMath.NextScheduledStart(exact), NEXT_EVENT_START, "next start at exact gap")
			check(
				not WeatherMath.HasPopperScheduleGap(tight),
				"refuse when gap is shorter than shower"
			)
			check(
				WeatherMath.HasPopperScheduleGap(exact),
				"allow when shower ends exactly at next start"
			)
		end,
	},
	{
		name = "rollover at the exact start and right after an event",
		run = function()
			local after = NEXT_EVENT_START + Config.WeatherEverySeconds
			eq(
				WeatherMath.NextScheduledStart(NEXT_EVENT_START),
				after,
				"exact start rolls to the next slot"
			)
			eq(
				WeatherMath.NextScheduledStart(NEXT_EVENT_START + Config.WeatherSeconds),
				after,
				"right after the event"
			)
			local warning = NEXT_EVENT_START - Config.WeatherWarningSeconds
			check(not WeatherMath.HasPopperScheduleGap(warning), "refuse during the warning")
		end,
	},
	{
		name = "huge finite clock returns without recursion",
		run = function()
			local start = WeatherMath.NextScheduledStart(1e20)
			check(start == start and start ~= math.huge, "finite next start")
			WeatherMath.HasPopperScheduleGap(1e20)
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("WeatherMath.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("WeatherMath.spec: %d passed"):format(#CASES))
	return #CASES
end
