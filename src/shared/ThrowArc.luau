--!strict
-- Throw flight shape for FoodFx (overhaul 1.1). Pure math so the spec can check it.
-- Progress eases in (power > 1): the food leaves the hand a little slower and arrives fast,
-- so the bite lands with weight instead of drifting in at constant speed.
-- The scale curve pops the food out of the hand (small -> overshoot -> 1) and shrinks it
-- as the blob swallows it.

local ThrowArc = {}

export type Juice = {
	Ease: number, -- progress power; 1 = the old constant speed
	LaunchShare: number, -- share of the flight spent on the launch pop
	LaunchFrom: number, -- scale at the moment of release
	LaunchOvershoot: number, -- peak scale of the pop, before it settles to 1
	SwallowShare: number, -- share of the flight at the end spent shrinking into the mouth
	SwallowTo: number, -- scale when it reaches the mouth
}

function ThrowArc.Progress(t: number, ease: number): number
	local clamped = math.clamp(t, 0, 1)
	return clamped ^ math.max(ease, 0.01)
end

-- Same parabola FoodFx always used, on eased progress p.
function ThrowArc.Position(start: Vector3, target: Vector3, arcHeight: number, p: number): Vector3
	return start:Lerp(target, p) + Vector3.yAxis * (4 * arcHeight * p * (1 - p))
end

function ThrowArc.Scale(t: number, juice: Juice): number
	local clamped = math.clamp(t, 0, 1)
	local launch = math.max(juice.LaunchShare, 1e-3)
	if clamped < launch then
		-- Rise to the overshoot over the first 60% of the pop, then settle to 1.
		local local01 = clamped / launch
		if local01 < 0.6 then
			local k = local01 / 0.6
			local eased = 1 - (1 - k) * (1 - k) -- quad out
			return juice.LaunchFrom + (juice.LaunchOvershoot - juice.LaunchFrom) * eased
		end
		local k = (local01 - 0.6) / 0.4
		return juice.LaunchOvershoot + (1 - juice.LaunchOvershoot) * k * k * (3 - 2 * k)
	end
	local swallow = math.max(juice.SwallowShare, 0)
	local swallowStart = 1 - swallow
	if swallow > 0 and clamped > swallowStart then
		local k = (clamped - swallowStart) / swallow
		return 1 + (juice.SwallowTo - 1) * k * k -- quad in: holds size, then drops fast
	end
	return 1
end

return table.freeze(ThrowArc)
