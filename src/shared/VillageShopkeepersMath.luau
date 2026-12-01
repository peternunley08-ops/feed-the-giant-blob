--!strict
-- Pure math for the village shopkeepers (issue #238): where a keeper stands behind a counter,
-- the near/leave check, idle sway, the wave arm angle and speech line rotation.

local VillageShopkeepersMath = {}

-- Room-space spot (X, 0, Z) behind a counter given as { x, z, length }; the caller adds floor Y.
function VillageShopkeepersMath.standSpot(counter: { number }, behind: number): Vector3
	return Vector3.new(counter[1], 0, counter[2] + behind)
end

-- Near with hysteresis: enter inside `enter`, stay near until farther than `leave`.
function VillageShopkeepersMath.nearState(
	wasNear: boolean,
	distance: number,
	enter: number,
	leave: number
): boolean
	if wasNear then
		return distance <= leave
	end
	return distance <= enter
end

-- Smooth -1..1 idle sway; `phase` keeps neighbouring keepers out of step.
function VillageShopkeepersMath.sway(t: number, phase: number, hz: number): number
	return math.sin(t * hz * 2 * math.pi + phase)
end

-- Wave arm angle in radians (0 = hanging down). Raises, swings `swings` times, then lowers.
function VillageShopkeepersMath.waveAngle(
	elapsed: number,
	duration: number,
	swings: number,
	raise: number,
	swing: number
): number
	if duration <= 0 or elapsed <= 0 or elapsed >= duration then
		return 0
	end
	local u = elapsed / duration
	local envelope = math.clamp(math.min(u, 1 - u) / 0.2, 0, 1)
	return envelope * (raise + swing * math.sin(u * swings * 2 * math.pi))
end

-- Next 1-based line index after `index`, wrapping; a bad count falls back to 1.
function VillageShopkeepersMath.nextLine(index: number, count: number): number
	if count <= 0 then
		return 1
	end
	return index % count + 1
end

return table.freeze(VillageShopkeepersMath)
