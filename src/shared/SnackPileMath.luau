--!strict

local SnackPileMath = {}

function SnackPileMath.CanAttack(
	power: number,
	needed: number,
	distance: number,
	range: number
): boolean
	return power > 0 and power >= needed and distance <= range
end

function SnackPileMath.Damage(hp: number, power: number, elapsed: number): number
	return math.max(0, hp - power * elapsed)
end

return table.freeze(SnackPileMath)
