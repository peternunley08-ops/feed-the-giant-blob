--!strict
-- Snack-While-Away math, shared so the server's fill and the client's "Full in" line agree.

local Config = require(script.Parent.Config)

local OfflineMath = {}

-- Seconds an empty blob needs to fill completely while its owner is away.
function OfflineMath.FillSeconds(): number
	return Config.OfflineFillHours * 3600
end

-- Mass gained for `elapsed` offline seconds, before the PopMass cap.
-- Bad, negative (future timestamp) or zero inputs give 0.
function OfflineMath.Gain(elapsed: number, popMass: number): number
	if
		elapsed ~= elapsed
		or popMass ~= popMass
		or elapsed <= 0
		or elapsed == math.huge
		or popMass <= 0
		or popMass == math.huge
	then
		return 0
	end
	local fillSeconds = OfflineMath.FillSeconds()
	if elapsed >= fillSeconds then
		return popMass
	end
	return popMass * elapsed / fillSeconds
end

-- Seconds until a blob at `mass` would be full if its owner left now. 0 when already full.
function OfflineMath.SecondsToFull(mass: number, popMass: number): number
	if mass ~= mass or popMass ~= popMass or popMass <= 0 or popMass == math.huge then
		return 0
	end
	local missing = math.clamp(popMass - mass, 0, popMass)
	return math.ceil(missing / popMass * OfflineMath.FillSeconds())
end

-- "2d 03h", "2h 05m", "45m". Anything under a minute reads "1m".
function OfflineMath.FormatDuration(seconds: number): string
	local total = if seconds ~= seconds or seconds == math.huge
		then 0
		else math.max(math.floor(seconds), 0)
	local minutes = math.max(math.floor(total / 60), 1)
	local hours = math.floor(minutes / 60)
	local days = math.floor(hours / 24)
	if days > 0 then
		return string.format("%dd %02dh", days, hours % 24)
	end
	if hours > 0 then
		return string.format("%dh %02dm", hours, minutes % 60)
	end
	return string.format("%dm", minutes)
end

return table.freeze(OfflineMath)
