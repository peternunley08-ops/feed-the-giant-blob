--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["TreatsMath.spec"])()

local TreatsMath = require(script.Parent.TreatsMath)

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 1e-4
end

return function()
	local M = TreatsMath

	-- Alignment: matches VillageHomes' at(x, y, z) = (base + (0, baseY, 0)) * CFrame.new(x, y, z).
	local base = CFrame.lookAt(Vector3.new(120, 4, -60), Vector3.zero)
	local baseY, offset = 2.5, Vector3.new(-3.5, 5.7, 4.5)
	local clientAt = (base + Vector3.new(0, baseY, 0)) * CFrame.new(offset.X, offset.Y, offset.Z)
	local pos = M.anchorPosition(base, baseY, offset)
	assert(near(pos, clientAt.Position), "anchor matches the client's room coordinates")
	assert(
		near((base + Vector3.new(0, baseY, 0)):PointToObjectSpace(pos), offset),
		"anchor round-trips to the room offset"
	)
	assert(
		near(M.anchorPosition(base, baseY + 3, offset), pos + Vector3.new(0, 3, 0)),
		"a taller ground lift moves the anchor straight up"
	)
	local turned = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi, 0)
	assert(
		near(M.anchorPosition(turned, 0, Vector3.new(1, 2, 3)), Vector3.new(-1, 2, -3)),
		"the room offset turns with the building"
	)

	-- Reach: prompt distance plus slack, inclusive.
	assert(M.inReach(Vector3.zero, Vector3.new(10, 0, 0), 7, 3), "exactly at the limit is in reach")
	assert(not M.inReach(Vector3.zero, Vector3.new(10.1, 0, 0), 7, 3), "past the slack is out")

	-- Decisions: cooldown first, then held, then Backpack.
	assert(M.decide(100, nil, false, false) == "grant", "first trigger grants")
	assert(M.decide(100, 99, false, false) == "grant", "an expired cooldown grants")
	assert(M.decide(100, 100, false, false) == "grant", "the exact ready time grants")
	assert(M.decide(100, 105, false, false) == "cooldown", "inside the cooldown is refused")
	assert(M.decide(100, 105, true, false) == "cooldown", "cooldown wins over ownership")
	assert(M.decide(100, 105, false, true) == "cooldown", "cooldown wins over equip")
	assert(M.decide(100, nil, true, false) == "owned", "holding one refuses a second")
	assert(M.decide(100, 90, true, false) == "owned", "ownership counts after the cooldown too")
	assert(M.decide(100, nil, false, true) == "equip", "one in the Backpack gets equipped")
end
