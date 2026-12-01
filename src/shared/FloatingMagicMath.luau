--!strict
-- Pure math for FloatingMagic (issue #214): looping timers, edge fades, how many sky lanterns
-- to show for how dark the sky is, and the phase-offset sine used for every bob and sway.

local FloatingMagicMath = {}

-- Which loop (whole number) and how far through it (0..1) a timer with this period is at
-- server time `now`. `offset` is a share of a loop, so many items can start staggered.
function FloatingMagicMath.cycle(now: number, period: number, offset: number): (number, number)
	local x = now / period + offset
	local index = math.floor(x)
	return index, x - index
end

-- 0 at both ends of a loop, 1 in the middle; `edge` is the share of the loop each fade takes.
function FloatingMagicMath.fade(frac: number, edge: number): number
	return math.clamp(math.min(frac, 1 - frac) / edge, 0, 1)
end

function FloatingMagicMath.mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Lanterns lit out of `max`: `minShare` of them in full daylight, all at the darkest night.
function FloatingMagicMath.activeCount(max: number, minShare: number, darkness: number): number
	local share = minShare + (1 - minShare) * math.clamp(darkness, 0, 1)
	return math.floor(max * share + 0.5)
end

-- A sine of `amp` studs at `hz` cycles per second, shifted by `phase` radians.
function FloatingMagicMath.bob(now: number, phase: number, amp: number, hz: number): number
	return amp * math.sin(now * hz * 2 * math.pi + phase)
end

return table.freeze(FloatingMagicMath)
