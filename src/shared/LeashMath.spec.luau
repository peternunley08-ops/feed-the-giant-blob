--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["LeashMath.spec"])()

local Config = require(script.Parent.Config)
local LeashMath = require(script.Parent.LeashMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-5
end

return function()
	-- Smoothing: no time, no move; more time, more move; always below 1; same over two half steps.
	assert(LeashMath.smoothAlpha(8, 0) == 0, "zero dt should not move")
	assert(LeashMath.smoothAlpha(0, 1) == 0, "zero k should not move")
	local a1 = LeashMath.smoothAlpha(8, 1 / 60)
	local a2 = LeashMath.smoothAlpha(8, 1 / 30)
	assert(a1 > 0 and a1 < a2 and a2 < 1, "alpha should grow with dt and stay below 1")
	assert(near(1 - (1 - a1) * (1 - a1), a2), "two small steps should equal one big step")
	assert(LeashMath.smoothAlpha(-5, -1) == 0, "negative inputs clamp to no move")

	-- Formation: facing -Z, pets sit on an arc behind (+Z), mirrored left/right of the owner.
	local root = Vector3.new(10, 5, 20)
	local look = Vector3.new(0, 0, -1)
	local one = LeashMath.followTarget(root, look, 1, 1, 4, 30, -1)
	assert(near(one.X, 10) and near(one.Y, 4) and near(one.Z, 24), "single pet should sit behind")
	local first = LeashMath.followTarget(root, look, 1, 3, 4, 30, -1)
	local middle = LeashMath.followTarget(root, look, 2, 3, 4, 30, -1)
	local last = LeashMath.followTarget(root, look, 3, 3, 4, 30, -1)
	assert(near(middle.X, 10) and near(middle.Z, 24), "middle pet should sit straight behind")
	assert(near(first.X - 10, -(last.X - 10)) and first.X ~= last.X, "arc should be mirrored")
	assert(near(first.Z, last.Z) and first.Z < middle.Z, "outer pets curve in toward the owner")
	local left = LeashMath.followTarget(root, look, 1, 2, 4, 30, -1)
	local right = LeashMath.followTarget(root, look, 2, 2, 4, 30, -1)
	assert(left.X < 10 and right.X > 10 and near(left.Z, right.Z), "two pets sit one each side")
	-- Every slot of a full lineup stays 3-6 studs back from the owner.
	for slots = 1, Config.BabyMaxFollowers do
		for index = 1, slots do
			local spot = LeashMath.followTarget(
				root,
				look,
				index,
				slots,
				Config.LeashFollowDistance,
				Config.LeashArcStepDegrees,
				0
			)
			local gap = (spot - root).Magnitude
			assert(gap >= 3 - 1e-5 and gap <= 6 + 1e-5, "pet should trail 3-6 studs back")
			assert(spot.Z > root.Z, "every pet should stay behind the owner")
		end
	end
	-- Facing +X: behind is -X.
	local east = LeashMath.followTarget(root, Vector3.xAxis, 1, 1, 4, 30, 0)
	assert(near(east.X, 6) and near(east.Z, 20), "facing +X should put the pet at -X")
	-- Looking straight up (zero flat heading) must not make NaNs.
	local up = LeashMath.followTarget(root, Vector3.yAxis, 1, 2, 4, 30, 0)
	assert(up.X == up.X and up.Y == up.Y and up.Z == up.Z, "vertical look should not give NaN")
	-- A tilted look keeps the pet at the owner's height (only floatOffset moves Y).
	local tilted = LeashMath.followTarget(root, Vector3.new(0, 0.7, -0.7), 1, 1, 4, 30, 0)
	assert(near(tilted.Y, 5), "pitch should not change height")

	-- Lift: walking hops (never below the ground spot), standing floats gently.
	for step = 0, 20 do
		local t = step * 0.05
		local hop = LeashMath.lift(t, 0, 10, 2, 0.9, 9, 0.4, 3)
		assert(hop >= 0 and hop <= 0.9 + 1e-5, "hop should stay between 0 and hop height")
		local bob = LeashMath.lift(t, 0, 0, 2, 0.9, 9, 0.4, 3)
		assert(math.abs(bob) <= 0.4 + 1e-5, "idle float should stay within bob height")
	end
	assert(near(LeashMath.lift(0.1, 0, 2, 2, 0.9, 9, 0.4, 3), math.sin(0.3) * 0.4), "edge floats")

	-- Orbit: stays on the circle, evenly spaced, sits at the blob's base plus a hop.
	local size = Vector3.new(10, 8, 10)
	for index = 1, 3 do
		local offset = LeashMath.orbitOffset(7.5, index, 3, size)
		assert(near(Vector3.new(offset.X, 0, offset.Z).Magnitude, 7), "orbit radius should be 7")
		assert(offset.Y >= -3 - 1e-5 and offset.Y <= -2 + 1e-5, "orbit hop out of range")
	end
	local p1 = LeashMath.orbitOffset(0, 1, 2, size)
	local p2 = LeashMath.orbitOffset(0, 2, 2, size)
	assert(near(p1.X, -p2.X) and near(p1.Z, -p2.Z), "two pets should sit opposite each other")

	local pile = Vector3.new(10, 2, -20)
	local attackA = LeashMath.pileTarget(pile, 1, 2, 3, 0.5)
	local attackB = LeashMath.pileTarget(pile, 2, 2, 3, 0.5)
	assert(attackA and attackB, "an active pile supplies movement targets")
	assert(near(attackA.Y, 2.5) and near(attackB.Y, 2.5), "attackers stay above the pile base")
	assert(near((attackA - attackB).Magnitude, 6), "two attackers stand on opposite sides")
	assert(
		LeashMath.pileTarget(nil, 1, 2, 3, 0.5) == nil,
		"clearing the pile restores normal movement"
	)

	-- Home/away: inside the limit orbits, outside follows, hysteresis keeps it from flickering.
	local body = Vector3.new(0, 10, 0)
	assert(LeashMath.shouldOrbit(Vector3.new(7, 3, 0), body, 5, 8, false, 4), "within 8 studs")
	assert(not LeashMath.shouldOrbit(Vector3.new(14, 3, 0), body, 5, 8, false, 4), "past 8 studs")
	assert(LeashMath.shouldOrbit(Vector3.new(14, 3, 0), body, 5, 8, true, 4), "hysteresis holds")
	assert(not LeashMath.shouldOrbit(Vector3.new(20, 3, 0), body, 5, 8, true, 4), "far leaves home")
	assert(LeashMath.shouldOrbit(Vector3.new(0, 300, 0), body, 5, 8, false, 4), "height is ignored")

	-- Snap, cull and far-rate decisions.
	assert(not LeashMath.shouldSnap(60, 60) and LeashMath.shouldSnap(60.1, 60), "snap edge")
	assert(Config.LeashSnapDistance >= 60, "pets past 60 studs should jump back to the owner")
	assert(not LeashMath.isFar(60, 60) and LeashMath.isFar(60.1, 60), "cull edge")
	assert(not LeashMath.rateDue(0.05, 10) and LeashMath.rateDue(0.1, 10), "10 Hz edge")
	assert(LeashMath.rateDue(0, 0), "hz of 0 should update every frame")

	-- Config sanity: every rarity has a look, and glow never drops as rarity rises.
	local previousGlow = 0
	for _, rarity in Config.BabyRarities do
		local entry = (Config.LeashLooks :: any)[rarity.Id]
		assert(entry ~= nil, "missing leash look for " .. rarity.Id)
		assert(entry.SizeScale >= 1, "pets should never shrink")
		assert(entry.GlowBrightness >= previousGlow, "glow should not drop with rarity")
		previousGlow = entry.GlowBrightness
	end
	assert(Config.LeashSnapDistance > Config.LeashFollowDistance, "snap must exceed follow gap")
end
