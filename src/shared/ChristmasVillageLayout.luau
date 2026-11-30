--!strict
-- Pure layout math for the Blobmas Village set piece (issue #130).

local MAP_HALF = 276
local PLOT_CLEAR = 30
local PLOT_PAD_HALF = 20
local SPAWN_PAD_HALF = 4
local COTTAGE_RING = 32
local COTTAGE_COUNT = 6
local COTTAGE_MAX_SCALE = 1.12
local COTTAGE_ROOF_OVERHANG = 1.2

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
		local toTree = flat(center - pos)
		local yaw = math.atan2(-toTree.X, -toTree.Z)
		table.insert(slots, { position = pos, yaw = yaw })
	end
	return slots
end

function ChristmasVillageLayout.cottageFootprintHalfExtents(scale: number): (number, number)
	local w, d = 7 * scale, 5.5 * scale
	local roofHalfX = (w + COTTAGE_ROOF_OVERHANG) / 2
	local snowHalfX = w / 2 + 0.5 + (2.8 * scale) / 2
	local halfX = math.max(roofHalfX, snowHalfX)
	local halfZ = (d + COTTAGE_ROOF_OVERHANG) / 2
	return halfX, halfZ
end

local function cottageCorners(
	position: Vector3,
	yaw: number,
	halfX: number,
	halfZ: number
): { Vector3 }
	local base = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	local corners: { Vector3 } = {}
	for _, lx in { -halfX, halfX } do
		for _, lz in { -halfZ, halfZ } do
			table.insert(corners, (base * CFrame.new(lx, 0, lz)).Position)
		end
	end
	return corners
end

local function cottageFootprintBoundaryPoints(
	position: Vector3,
	yaw: number,
	halfX: number,
	halfZ: number
): { Vector3 }
	local points = cottageCorners(position, yaw, halfX, halfZ)
	local base = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	for _, lx in { -halfX, halfX } do
		table.insert(points, (base * CFrame.new(lx, 0, 0)).Position)
	end
	for _, lz in { -halfZ, halfZ } do
		table.insert(points, (base * CFrame.new(0, 0, lz)).Position)
	end
	return points
end

local function distancePointToSegment(point: Vector3, a: Vector3, b: Vector3): number
	local ab, ap = flat(b - a), flat(point - a)
	local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (ap - ab * t).Magnitude
end

-- Exact 2D distance from a segment to the rotated footprint rectangle. For a segment
-- and a convex box that don't intersect, the minimum is at a segment endpoint or a box
-- corner; if they intersect, a corner is within the box diagonal (< PLOT_CLEAR) anyway.
local function segmentToFootprintDistance(
	a: Vector3,
	b: Vector3,
	position: Vector3,
	yaw: number,
	halfX: number,
	halfZ: number
): number
	local cf = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	local la, lb = flat(cf:PointToObjectSpace(a)), flat(cf:PointToObjectSpace(b))
	local function toRect(p: Vector3): number
		local dx = math.max(math.abs(p.X) - halfX, 0)
		local dz = math.max(math.abs(p.Z) - halfZ, 0)
		return math.sqrt(dx * dx + dz * dz)
	end
	local best = math.min(toRect(la), toRect(lb))
	for _, lx in { -halfX, halfX } do
		for _, lz in { -halfZ, halfZ } do
			best = math.min(best, distancePointToSegment(Vector3.new(lx, 0, lz), la, lb))
		end
	end
	return best
end

local function pointInAxisRect(point: Vector3, center: Vector3, half: number): boolean
	return math.abs(point.X - center.X) <= half and math.abs(point.Z - center.Z) <= half
end

local function orientedRectHitsAxisRect(
	position: Vector3,
	yaw: number,
	halfX: number,
	halfZ: number,
	center: Vector3,
	half: number
): boolean
	local cf = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	for _, lx in { -half, half } do
		for _, lz in { -half, half } do
			local localP = cf:PointToObjectSpace(center + Vector3.new(lx, 0, lz))
			if math.abs(localP.X) <= halfX and math.abs(localP.Z) <= halfZ then
				return true
			end
		end
	end
	for _, corner in cottageCorners(position, yaw, halfX, halfZ) do
		if pointInAxisRect(corner, center, half) then
			return true
		end
	end
	local localCenter = cf:PointToObjectSpace(center)
	return math.abs(localCenter.X) <= halfX and math.abs(localCenter.Z) <= halfZ
end

function ChristmasVillageLayout.cottageOverlapsPlotPad(
	position: Vector3,
	yaw: number,
	scale: number,
	padCenter: Vector3
): boolean
	local halfX, halfZ = ChristmasVillageLayout.cottageFootprintHalfExtents(scale)
	return orientedRectHitsAxisRect(position, yaw, halfX, halfZ, padCenter, PLOT_PAD_HALF)
end

function ChristmasVillageLayout.cottageOverlapsSpawnPad(
	position: Vector3,
	yaw: number,
	scale: number,
	spawnCenter: Vector3
): boolean
	local halfX, halfZ = ChristmasVillageLayout.cottageFootprintHalfExtents(scale)
	return orientedRectHitsAxisRect(position, yaw, halfX, halfZ, spawnCenter, SPAWN_PAD_HALF)
end

function ChristmasVillageLayout.cottageNearPlotLaneWithFootprint(
	position: Vector3,
	yaw: number,
	scale: number
): boolean
	local halfX, halfZ = ChristmasVillageLayout.cottageFootprintHalfExtents(scale)
	for _, seg in plotSegments do
		if segmentToFootprintDistance(seg.a, seg.b, position, yaw, halfX, halfZ) < PLOT_CLEAR then
			return true
		end
	end
	for _, pad in PAD_CENTERS do
		if ChristmasVillageLayout.cottageOverlapsPlotPad(position, yaw, scale, pad) then
			return true
		end
	end
	return false
end

ChristmasVillageLayout.COTTAGE_MAX_SCALE = COTTAGE_MAX_SCALE

function ChristmasVillageLayout.isInsideMap(position: Vector3): boolean
	return math.abs(position.X) <= MAP_HALF and math.abs(position.Z) <= MAP_HALF
end

function ChristmasVillageLayout.cottageInsideMap(
	position: Vector3,
	yaw: number,
	scale: number
): boolean
	local halfX, halfZ = ChristmasVillageLayout.cottageFootprintHalfExtents(scale)
	for _, p in cottageFootprintBoundaryPoints(position, yaw, halfX, halfZ) do
		if not ChristmasVillageLayout.isInsideMap(p) then
			return false
		end
	end
	return true
end

function ChristmasVillageLayout.cottageFacesTree(
	slotPosition: Vector3,
	yaw: number,
	treeCenter: Vector3
): boolean
	local toTree = flat(treeCenter - slotPosition).Unit
	local look = (CFrame.new(slotPosition) * CFrame.Angles(0, yaw, 0)).LookVector
	local flatLook = flat(look).Unit
	return flatLook:Dot(toTree) > 0.99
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
