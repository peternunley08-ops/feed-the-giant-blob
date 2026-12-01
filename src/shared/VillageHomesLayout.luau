--!strict
-- Where the walk-in village buildings stand. Each base CFrame sits on the ground with -Z
-- (the door side) facing the map center.

local Config = require(script.Parent.Config)

local HOMES = Config.Season.Scenes.Homes

export type Slot = { kind: string, base: CFrame }

local VillageHomesLayout = {}

VillageHomesLayout.WIDTH = 22 -- along local X
VillageHomesLayout.DEPTH = 18 -- along local Z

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
