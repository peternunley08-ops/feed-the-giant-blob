--!strict
-- Where the walk-in village buildings stand. Each base CFrame sits on the ground with -Z
-- (the door side) facing the map center.

local Config = require(script.Parent.Config)

local HOMES = Config.Season.Scenes.Homes

export type Slot = { kind: string, base: CFrame }

local VillageHomesLayout = {}

VillageHomesLayout.WIDTH = 22 -- along local X
VillageHomesLayout.DEPTH = 18 -- along local Z
VillageHomesLayout.FLOOR = 1 -- floor top
VillageHomesLayout.HEIGHT = 12 -- floor top (1) + wall height (11); the roof sits above
VillageHomesLayout.WALL = 0.8 -- wall thickness
VillageHomesLayout.DOOR_WIDTH = 6
VillageHomesLayout.DOOR_HEIGHT = 8
VillageHomesLayout.HEARTH_X = 6 -- the home fireplace's room X; its back is on the +Z wall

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
