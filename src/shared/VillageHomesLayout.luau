--!strict
-- Where the walk-in village buildings stand. Each base CFrame sits on the ground with -Z
-- (the door side) facing the map center.

local Config = require(script.Parent.Config)

local HOMES = Config.Season.Scenes.Homes
local SEATS = Config.Season.Interiors.Seat

export type Slot = { kind: string, base: CFrame }
export type SeatSpot = { cf: CFrame, size: Vector3 }

local VillageHomesLayout = {}

VillageHomesLayout.WIDTH = 22 -- along local X
VillageHomesLayout.DEPTH = 18 -- along local Z
VillageHomesLayout.FLOOR = 1 -- floor top
VillageHomesLayout.HEIGHT = 12 -- floor top (1) + wall height (11); the roof sits above
VillageHomesLayout.WALL = 0.8 -- wall thickness
VillageHomesLayout.DOOR_WIDTH = 6
VillageHomesLayout.DOOR_HEIGHT = 8
VillageHomesLayout.HEARTH_X = 6 -- the home fireplace's room X; its back is on the +Z wall
VillageHomesLayout.STOOL_OFFSET = 2.4 -- each table has a stool this far to its left and right
VillageHomesLayout.STOOL_HEIGHT = 1.6 -- stool top above the floor; the table's center is as high
VillageHomesLayout.SOFA_X = 5 -- the home sofa's room X and Z
VillageHomesLayout.SOFA_Z = -1
VillageHomesLayout.SOFA_HEIGHT = 1.4 -- sofa base top above the floor

-- Table centers (room X, Z) per building kind; Toys has none.
VillageHomesLayout.TABLES = {
	Coffee = { { -6.5, -4 }, { -6.5, 0.5 }, { 6.5, -4 }, { 6.5, 0.5 } },
	Bakery = { { -4.5, -4 }, { 4.5, -4 } },
	Sweets = { { -4.5, -4 }, { 4.5, -4 } },
	Books = { { 0, 0.5 } },
	Home = { { -5.5, -4.5 } },
} :: { [string]: { { number } } }

-- Counter centers (room X, Z) and length per kind; VillageHomes builds counters from this and
-- shopkeepers stand behind them. Kinds without a counter (Books, Home) are absent. COUNTER_DEPTH is the wood trim's front-to-back size.
VillageHomesLayout.COUNTERS = {
	Coffee = { 0, 4.5, 12 },
	Bakery = { 0, 4.5, 10 },
	Sweets = { 0, 4.5, 10 },
	Toys = { 0, 5, 8 },
} :: { [string]: { number } }
VillageHomesLayout.COUNTER_DEPTH = 2.6

function VillageHomesLayout.slots(): { Slot }
	local slots: { Slot } = {}
	for i, degrees in HOMES.GapAngles do
		local a = math.rad(degrees)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local side = Vector3.new(-out.Z, 0, out.X)
		for _, entry in { { HOMES.Shops[i], 1 }, { "Home", -1 } } do
			local pos = out * HOMES.Ring + side * HOMES.Pair * entry[2]
			table.insert(slots, {
				kind = entry[1] :: string,
				base = CFrame.lookAt(pos, Vector3.new(0, 0, 0)),
			})
		end
	end
	return slots
end

-- Index into slots() of the `kind` building closest (on the ground plane) to `p`, else nil.
function VillageHomesLayout.slotIndexNear(kind: string, p: Vector3): number?
	local best: number?, bestDist = nil, math.huge
	for i, slot in VillageHomesLayout.slots() do
		if slot.kind == kind then
			local d =
				Vector3.new(p.X - slot.base.Position.X, 0, p.Z - slot.base.Position.Z).Magnitude
			if d < bestDist then
				best, bestDist = i, d
			end
		end
	end
	return best
end

-- The four corners of a slot's foundation (ground-snap samples these plus the center).
function VillageHomesLayout.corners(slot: Slot): { Vector3 }
	local hx, hz = VillageHomesLayout.WIDTH / 2, VillageHomesLayout.DEPTH / 2
	local out: { Vector3 } = {}
	for _, x in { -hx, hx } do
		for _, z in { -hz, hz } do
			table.insert(out, (slot.base * CFrame.new(x, 0, z)).Position)
		end
	end
	return out
end

-- Every seat in a `kind` room, in room space (origin on the floor-level base, floor top at
-- FLOOR). The client furniture and the server seats (VillageSeats) both read this. A sitter
-- faces the seat's -Z: stools face their table, the sofa faces the fireplace. Stool seats are
-- sunk into the (non-colliding) stool top; the sofa seat rests on the colliding sofa base.
function VillageHomesLayout.seatSpots(kind: string): { SeatSpot }
	local spots: { SeatSpot } = {}
	local top = VillageHomesLayout.FLOOR + VillageHomesLayout.STOOL_HEIGHT
	for _, at in VillageHomesLayout.TABLES[kind] or {} do
		local center = Vector3.new(at[1], top, at[2])
		for _, side in { -1, 1 } do
			local stool = center + Vector3.new(side * VillageHomesLayout.STOOL_OFFSET, 0, 0)
			table.insert(spots, {
				cf = CFrame.lookAt(stool, center) * CFrame.new(0, -SEATS.StoolSize.Y / 2, 0),
				size = SEATS.StoolSize,
			})
		end
	end
	if kind == "Home" then
		local sofaTop = CFrame.new(
			VillageHomesLayout.SOFA_X,
			VillageHomesLayout.FLOOR + VillageHomesLayout.SOFA_HEIGHT,
			VillageHomesLayout.SOFA_Z
		) * CFrame.Angles(0, math.pi, 0)
		table.insert(
			spots,
			{ cf = sofaTop * CFrame.new(0, SEATS.SofaSize.Y / 2, 0), size = SEATS.SofaSize }
		)
	end
	return spots
end

local cachedSlots: { Slot }? = nil
local lifts: { [number]: number } = {}

-- The client builder (VillageHomes) records how far ground-snap raised slot `index`, so
-- inside() matches the placed room. Unset slots count as 0.
function VillageHomesLayout.setLift(index: number, y: number)
	lifts[index] = y
end

-- How far ground-snap raised slot `index` (0 until VillageHomes has built it).
function VillageHomesLayout.lift(index: number): number
	return lifts[index] or 0
end

-- The building whose room contains p (inside the walls, under the ceiling), else nil.
function VillageHomesLayout.inside(p: Vector3): Slot?
	local all = cachedSlots or VillageHomesLayout.slots()
	cachedSlots = all -- the layout is fixed, and this runs several times a second
	for i, slot in all do
		local rel = (slot.base + Vector3.new(0, lifts[i] or 0, 0)):PointToObjectSpace(p)
		if
			math.abs(rel.X) < VillageHomesLayout.WIDTH / 2
			and math.abs(rel.Z) < VillageHomesLayout.DEPTH / 2
			and rel.Y > VillageHomesLayout.FLOOR
			and rel.Y < VillageHomesLayout.HEIGHT
		then
			return slot
		end
	end
	return nil
end

function VillageHomesLayout.covers(p: Vector3): boolean
	for _, slot in VillageHomesLayout.slots() do
		local c = slot.base.Position
		if Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude < HOMES.SkipRadius then
			return true
		end
	end
	return false
end

return VillageHomesLayout
