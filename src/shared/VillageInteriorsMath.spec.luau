--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["VillageInteriorsMath.spec"])()

local Config = require(script.Parent.Config)
local VillageInteriorsMath = require(script.Parent.VillageInteriorsMath)

return function()
	local door = Config.Season.Interiors.Door
	assert(
		door.CloseRange >= door.OpenRange,
		"close range must reach at least as far as open range"
	)

	-- A closed door opens only inside the open range; an open door holds until the close range.
	assert(VillageInteriorsMath.shouldOpen(11, false, 12, 18), "closed door ignored a near player")
	assert(not VillageInteriorsMath.shouldOpen(12, false, 12, 18), "closed door opened at its edge")
	assert(
		VillageInteriorsMath.shouldOpen(15, true, 12, 18),
		"open door shut inside the hysteresis band"
	)
	assert(
		not VillageInteriorsMath.shouldOpen(15, false, 12, 18),
		"closed door opened inside the band"
	)
	assert(
		not VillageInteriorsMath.shouldOpen(19, true, 12, 18),
		"open door stayed open past close range"
	)

	-- The flicker stays within +/- amount, actually moves, and differs per phase.
	local lo, hi = math.huge, -math.huge
	for i = 0, 400 do
		local f = VillageInteriorsMath.flicker(i * 0.05, 0.7, 2, 0.3)
		lo, hi = math.min(lo, f), math.max(hi, f)
	end
	assert(lo >= 0.7 - 1e-9 and hi <= 1.3 + 1e-9, "flicker left its band")
	assert(hi - lo > 0.2, "flicker barely moves")
	assert(
		VillageInteriorsMath.flicker(1, 0, 2, 0.3) ~= VillageInteriorsMath.flicker(1, 2, 2, 0.3),
		"phase did not offset the flicker"
	)
	print("VillageInteriorsMath.spec: OK")
end
