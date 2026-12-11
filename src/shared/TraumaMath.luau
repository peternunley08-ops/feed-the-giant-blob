--!strict
-- Trauma camera shake math (overhaul 1.2). Trauma is 0..1: hits add to it, time drains it,
-- and the shake uses trauma squared so a single small hit stays subtle.

local TraumaMath = {}

function TraumaMath.Add(trauma: number, amount: number): number
	return math.clamp(trauma + math.max(amount, 0), 0, 1)
end

function TraumaMath.Decay(trauma: number, perSecond: number, dt: number): number
	return math.max(trauma - perSecond * dt, 0)
end

function TraumaMath.Shake(trauma: number): number
	local t = math.clamp(trauma, 0, 1)
	return t * t
end

-- Highest combo milestone crossed going from `before` hits to `after` hits, or nil.
function TraumaMath.ComboCrossed(
	before: number,
	after: number,
	milestones: { [number]: number }
): number?
	local best: number? = nil
	for hits in milestones do
		if before < hits and after >= hits and (best == nil or hits > best) then
			best = hits
		end
	end
	return best
end

return table.freeze(TraumaMath)
