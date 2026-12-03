--!strict
-- Blob Race Track timing (issue #337): a finish counts only inside the time window.

local HomeRaceMath = {}

-- Seconds the run took, or nil when there was no start or the time is outside [min, max].
function HomeRaceMath.runTime(startedAt: number?, now: number, min: number, max: number): number?
	if not startedAt then
		return nil
	end
	local seconds = now - startedAt
	if seconds < min or seconds > max then
		return nil
	end
	return seconds
end

return table.freeze(HomeRaceMath)
