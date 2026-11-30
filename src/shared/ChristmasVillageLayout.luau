--!strict
-- Pure layout math for the Blobmas Village set piece (issue #130).

local MAP_HALF = 276
local PLOT_CLEAR = 30
local COTTAGE_RING = 32
local COTTAGE_COUNT = 6

export type CottageSlot = {
	position: Vector3,
	yaw: number,
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local PAD_CENTERS = {
	Vector3.new(140, 0, 0),
	Vector3.new(99, 0, 99),
	Vector3.new(0, 0, 140),
	Vector3.new(-99, 0, 99),
	Vector3.new(-140, 0, 0),
	Vector3.new(-99, 0, -99),
	Vector3.new(0, 0, -140),
	Vector3.new(99, 0, -99),
}

local SPAWN_CENTERS = {
	Vector3.new(188, 0, 0),
	Vector3.new(133, 0, 133),
	Vector3.new(0, 0, 188),
	Vector3.new(-133, 0, 133),
	Vector3.new(-188, 0, 0),
	Vector3.new(-133, 0, -133),
	Vector3.new(0, 0, -188),
	Vector3.new(133, 0, -133),
}

local plotSegments: { { a: Vector3, b: Vector3 } } = {}
for i = 1, #PAD_CENTERS do
	table.insert(plotSegments, { a = PAD_CENTERS[i], b = SPAWN_CENTERS[i] })
end

local ChristmasVillageLayout = {}

function ChristmasVillageLayout.stallPositions(center: Vector3): (Vector3, Vector3)
	return center + Vector3.new(-20, 0, 12), center + Vector3.new(-8, 0, 20)
end

function ChristmasVillageLayout.cottageSlots(center: Vector3): { CottageSlot }
	local slots: { CottageSlot } = {}
	local start = math.atan2(center.Z, center.X) + math.pi
	for i = 0, COTTAGE_COUNT - 1 do
		local angle = start + i * (2 * math.pi / COTTAGE_COUNT)
		local offset =
			Vector3.new(math.cos(angle) * COTTAGE_RING, 0, math.sin(angle) * COTTAGE_RING)
		local pos = center + offset
		local yaw = angle + math.pi
		table.insert(slots, { position = pos, yaw = yaw })
	end
	return slots
end

function ChristmasVillageLayout.isInsideMap(position: Vector3): boolean
	return math.abs(position.X) <= MAP_HALF and math.abs(position.Z) <= MAP_HALF
end

function ChristmasVillageLayout.isNearPlotLane(position: Vector3): boolean
	local p = flat(position)
	for _, seg in plotSegments do
		local ab, ap = flat(seg.b - seg.a), flat(p - seg.a)
		local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		if (ap - ab * t).Magnitude < PLOT_CLEAR then
			return true
		end
	end
	for _, pad in PAD_CENTERS do
		if (p - pad).Magnitude < 22 then
			return true
		end
	end
	return false
end

function ChristmasVillageLayout.gridExclusionRadius(villageRadius: number, margin: number): number
	return villageRadius + margin
end

function ChristmasVillageLayout.cellInVillage(
	cellCenter: Vector3,
	villageCenter: Vector3,
	exclusionRadius: number
): boolean
	return (flat(cellCenter - villageCenter)).Magnitude < exclusionRadius
end

return ChristmasVillageLayout
