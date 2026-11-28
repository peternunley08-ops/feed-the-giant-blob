--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local WeatherMath = require(ReplicatedStorage.Shared.WeatherMath)

local Weather = {}
local partyWeather = assert(WeatherMath.Get("SprinkleShower"))
local partyEndsAt = 0
local partyId = 0
local studioOffset: number? = nil
local initialized = false

local function scheduleOffset(): number
	return if RunService:IsStudio() then studioOffset or Config.WeatherScheduleOffsetSeconds else 0
end

local function sync()
	local now = workspace:GetServerTimeNow()
	local offset = scheduleOffset()
	local state = WeatherMath.StateAt(now + offset)
	local partyActive = now < partyEndsAt
	local active = if partyActive then partyWeather else state.active
	local warning = if partyActive then nil else state.warning
	-- Replicate deadlines in the clock domain shared with clients.
	workspace:SetAttribute(
		"WeatherEndsAt",
		if partyActive then partyEndsAt elseif active then state.endsAt - offset else 0
	)
	workspace:SetAttribute("WeatherStartsAt", if warning then state.startsAt - offset else 0)
	workspace:SetAttribute("Weather", if active then active.Id else "")
	workspace:SetAttribute("WeatherWarning", if warning then warning.Id else "")
end

function Weather.Current(): WeatherMath.Definition?
	local now = workspace:GetServerTimeNow()
	if now < partyEndsAt then
		return partyWeather
	end
	return WeatherMath.StateAt(now + scheduleOffset()).active
end

function Weather.MassMultiplier(): number
	local active = Weather.Current()
	return if active then active.MassMultiplier else 1
end

function Weather.CoinMultiplier(): number
	local active = Weather.Current()
	return if active then active.CoinMultiplier else 1
end

function Weather.EffectiveCooldown(baseCooldown: number): number
	local active = Weather.Current()
	return WeatherMath.EffectiveCooldown(baseCooldown, if active then active.Id else nil)
end

function Weather.TriggerPartyPopper(player: Player): boolean
	partyEndsAt = math.max(workspace:GetServerTimeNow(), partyEndsAt) + Config.WeatherSeconds
	sync()
	partyId += 1
	local name = if player.DisplayName ~= "" then player.DisplayName else player.Name
	ReplicatedStorage:SetAttribute("PartyPopperPlayer", name)
	ReplicatedStorage:SetAttribute("PartyPopperId", partyId)
	return true
end

function Weather.StudioSetOffset(seconds: number)
	if
		RunService:IsStudio()
		and typeof(seconds) == "number"
		and seconds == seconds
		and math.abs(seconds) < math.huge
	then
		studioOffset = seconds
		sync()
	end
end

function Weather.StudioTriggerPartyPopper(player: Player): boolean
	return RunService:IsStudio() and Weather.TriggerPartyPopper(player)
end

function Weather.Init()
	if initialized then
		return
	end
	initialized = true
	sync()
	task.spawn(function()
		while true do
			task.wait(Config.WeatherSyncSeconds)
			sync()
		end
	end)
end

return table.freeze(Weather)
