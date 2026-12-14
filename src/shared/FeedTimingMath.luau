--!strict

local timing = require(script.Parent.Config).BerryBay
local FeedTimingMath = {}

-- One gold crossing per period, reversing at the ends rather than jumping back.
function FeedTimingMath.Cursor(now: number): number
	return 1 - math.abs((now % (timing.Period * 2)) / timing.Period - 1)
end

function FeedTimingMath.InGold(now: number): boolean
	return math.abs(FeedTimingMath.Cursor(now) - 0.5) <= timing.Window / (2 * timing.Period)
end

function FeedTimingMath.Bonus(
	receivedAt: number,
	roundTrip: number,
	isOwner: boolean,
	auto: boolean,
	grew: boolean
): number
	if not isOwner or auto or not grew then
		return 0
	end
	-- Use only server measurements. Limit latency compensation to half a gold window.
	local delay = math.clamp(roundTrip / 2, 0, timing.Window / 2)
	return if FeedTimingMath.InGold(receivedAt - delay) then timing.BonusCoins else 0
end

return table.freeze(FeedTimingMath)
