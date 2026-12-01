--!strict
-- Pure math for village shop interactions (issue #231): candy wheel spin easing & ratchet
-- notches, cat purr-breathing, floating heart arcs, distance culling and prompt spacing.

local VillageShopsMath = {}

-- Smooth cubic ease-out in [0, 1].
function VillageShopsMath.spinEase(t: number): number
	local u = 1 - math.clamp(t, 0, 1)
	return 1 - u * u * u
end

-- Returns wheel angle (radians), ratchet notch index, and whether the spin is finished.
function VillageShopsMath.spinState(
	elapsed: number,
	duration: number,
	turns: number,
	notchesPerTurn: number
): (number, number, boolean)
	if duration <= 0 then
		local total = math.max(turns, 0)
		return total * 2 * math.pi, math.floor(total * math.max(notchesPerTurn, 0)), true
	end
	local progress = math.clamp(elapsed / duration, 0, 1)
	local eased = VillageShopsMath.spinEase(progress)
	local rev = eased * math.max(turns, 0)
	return rev * 2 * math.pi, math.floor(rev * math.max(notchesPerTurn, 0)), progress >= 1
end

-- Scale multiplier >= 1 for gentle purr-breathing; starts and ends at 1 for integer cycles.
function VillageShopsMath.breathScale(
	elapsed: number,
	duration: number,
	cycles: number,
	amplitude: number
): number
	if duration <= 0 or elapsed <= 0 or elapsed >= duration then
		return 1
	end
	local s = math.sin((elapsed / duration) * cycles * math.pi)
	return 1 + amplitude * s * s
end

-- Local offset and transparency (0..1) for heart `index` (1..count) floating up from the cat.
function VillageShopsMath.heartMotion(
	elapsed: number,
	duration: number,
	index: number,
	count: number,
	rise: number,
	spread: number
): (Vector3, number)
	if duration <= 0 or elapsed <= 0 or elapsed >= duration then
		return Vector3.zero, 1
	end
	local u = math.clamp(elapsed / duration, 0, 1)
	local frac = if count > 1 then (index - 1) / (count - 1) - 0.5 else 0
	local sway = math.sin(u * math.pi * 2 + index * 1.4) * 0.16
	local x = frac * spread * (0.4 + 0.6 * u) + sway
	local z = math.cos(index * 2.1) * spread * 0.25 * u
	local y = rise * VillageShopsMath.spinEase(u)
	local fade = if u < 0.15 then 1 - u / 0.15 elseif u > 0.65 then (u - 0.65) / 0.35 else 0
	return Vector3.new(x, y, z), math.clamp(fade, 0, 1)
end

-- True when `pos` stays at least `minDistance` studs away from every reserved spot in `avoid`.
function VillageShopsMath.isPromptSpaced(
	pos: Vector3,
	avoid: { Vector3 },
	minDistance: number
): boolean
	for _, spot in avoid do
		if (pos - spot).Magnitude < minDistance then
			return false
		end
	end
	return true
end

function VillageShopsMath.withinDistance(a: Vector3, b: Vector3, maxDistance: number): boolean
	return (a - b).Magnitude <= maxDistance
end

return table.freeze(VillageShopsMath)
