--!strict
-- Pure rules for the village interiors (VillageInteriors.luau): when a door swings open or shut,
-- and how a hearth light flickers.

local VillageInteriorsMath = {}

-- Opens inside openRange, then stays open until the player is past closeRange (closeRange >=
-- openRange), so a player standing at the edge does not make the door chatter.
function VillageInteriorsMath.shouldOpen(
	distance: number,
	isOpen: boolean,
	openRange: number,
	closeRange: number
): boolean
	if isOpen then
		return distance <= closeRange
	end
	return distance < openRange
end

-- Brightness multiplier in [1 - amount, 1 + amount]: two sines at unrelated rates, so the glow
-- wanders instead of pulsing. `phase` (radians) keeps neighbouring hearths out of step.
function VillageInteriorsMath.flicker(t: number, phase: number, hz: number, amount: number): number
	local wave = math.sin(math.pi * 2 * hz * t + phase)
		+ 0.5 * math.sin(math.pi * 2 * hz * 2.3 * t + phase * 1.7)
	return 1 + amount * wave / 1.5
end

return VillageInteriorsMath
