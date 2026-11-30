--!strict

local Config = require(script.Parent.Config)

export type Definition = typeof(Config.WeatherTypes[1])

local WeatherMath = {}

function WeatherMath.PickForIndex(eventIndex: number): Definition
	local roll = Random.new(eventIndex):NextInteger(1, 100)
	for _, definition in Config.WeatherTypes do
		roll -= definition.Chance
		if roll <= 0 then
			return definition
		end
	end
	error("Weather chances must sum to 100")
end

function WeatherMath.StateAt(now: number): {
	active: Definition?,
	endsAt: number,
	warning: Definition?,
	startsAt: number,
}
	local interval = Config.WeatherEverySeconds
	local index = math.floor((now - Config.WeatherOffsetSeconds) / interval)
	local start = index * interval + Config.WeatherOffsetSeconds
	local finish = start + Config.WeatherSeconds
	local nextStart = start + interval
	if now < finish then
		return {
			active = WeatherMath.PickForIndex(index),
			endsAt = finish,
			warning = nil,
			startsAt = 0,
		}
	end
	if now >= nextStart - Config.WeatherWarningSeconds then
		return {
			active = nil,
			endsAt = 0,
			warning = WeatherMath.PickForIndex(index + 1),
			startsAt = nextStart,
		}
	end
	return { active = nil, endsAt = 0, warning = nil, startsAt = 0 }
end

function WeatherMath.NextScheduledStart(now: number): number
	local interval = Config.WeatherEverySeconds
	local offset = Config.WeatherOffsetSeconds
	local index = math.floor((now - offset) / interval)
	local start = index * interval + offset
	local finish = start + Config.WeatherSeconds
	local nextStart = start + interval

	if now < finish then
		return nextStart
	end
	if now < nextStart then
		return nextStart
	end
	if now < nextStart + Config.WeatherSeconds then
		return nextStart + interval
	end
	return WeatherMath.NextScheduledStart(nextStart + Config.WeatherSeconds)
end

function WeatherMath.HasPopperScheduleGap(now: number): boolean
	return WeatherMath.NextScheduledStart(now) - now >= Config.WeatherSeconds
end

function WeatherMath.Get(id: string): Definition?
	for _, definition in Config.WeatherTypes do
		if definition.Id == id then
			return definition
		end
	end
	return nil
end

function WeatherMath.EffectiveCooldown(baseCooldown: number, weatherId: string?): number
	local active = if weatherId then WeatherMath.Get(weatherId) else nil
	local multiplier = if active then active.CooldownMultiplier else 1
	return math.max(Config.WeatherCooldownFloor, baseCooldown * multiplier)
end

return table.freeze(WeatherMath)
