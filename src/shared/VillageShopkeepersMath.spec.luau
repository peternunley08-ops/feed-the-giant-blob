--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["VillageShopkeepersMath.spec"])()

local Config = require(script.Parent.Config)
local VillageHomesLayout = require(script.Parent.VillageHomesLayout)
local VillageShopkeepersMath = require(script.Parent.VillageShopkeepersMath)

-- Same XZ footprint, ignoring height: a keeper is tall, so only the floor distance matters.
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

return function()
	local K = Config.Season.Shopkeepers
	local S = Config.Season.Shops
	local function near(a: number, b: number, label: string)
		assert(math.abs(a - b) < 1e-4, ("%s: expected %s, got %s"):format(label, b, a))
	end

	-- 1. Every keeper with a counter stands behind it, inside the room, clear of every prompt.
	local keepers = 0
	for _, look in K.Looks do
		local counter = VillageHomesLayout.COUNTERS[look.Kind]
		if not counter then
			continue -- no counter, no keeper (Books today)
		end
		keepers += 1
		local spot = VillageShopkeepersMath.standSpot(counter, K.Behind)
		assert(spot.X == counter[1] and spot.Y == 0, look.Kind .. ": centered on the counter")
		assert(
			spot.Z - counter[2] >= VillageHomesLayout.COUNTER_DEPTH / 2 + 0.6,
			look.Kind .. ": behind the counter, not inside it"
		)
		assert(
			spot.Z + 0.6 < VillageHomesLayout.DEPTH / 2 - VillageHomesLayout.WALL,
			look.Kind .. ": inside the back wall"
		)
		local avoid: { Vector3 } = {}
		for _, item in Config.Season.Treats.Items do
			if item.Shop == look.Kind then
				table.insert(avoid, flat(item.Offset))
			end
		end
		table.insert(avoid, flat(S.CoffeeCatSpot + S.CoffeeCatPromptOffset))
		table.insert(avoid, flat(S.BakeryRegisterSpot + S.BakeryRegisterPromptOffset))
		table.insert(avoid, flat(S.SweetsPromptSpot))
		for _, anchor in avoid do
			assert(
				(flat(spot) - anchor).Magnitude >= K.MinSpacing,
				look.Kind .. ": keeper too close to a prompt anchor"
			)
		end
		assert(#look.Lines >= 1, look.Kind .. ": has a speech line")
		for _, line in look.Lines do
			assert(#line <= 40, look.Kind .. ": speech line stays short")
		end
	end
	assert(keepers >= 4, "Coffee, Bakery, Sweets and Toys all get a keeper")

	-- 2. Near/leave hysteresis: enter at NearDistance, stay until LeaveDistance.
	local n, l = K.NearDistance, K.LeaveDistance
	assert(l > n, "leave distance beats near distance")
	assert(VillageShopkeepersMath.nearState(false, n, n, l), "enters at the edge")
	assert(not VillageShopkeepersMath.nearState(false, n + 0.1, n, l), "outside stays out")
	assert(VillageShopkeepersMath.nearState(true, l, n, l), "inside the leave band stays near")
	assert(not VillageShopkeepersMath.nearState(true, l + 0.1, n, l), "past leave resets")

	-- 3. Wave raises, swings and lowers back to rest; line index wraps.
	local raise, swing = math.rad(K.WaveRaiseDeg), math.rad(K.WaveSwingDeg)
	near(VillageShopkeepersMath.waveAngle(0, K.WaveSeconds, K.WaveSwings, raise, swing), 0, "start")
	near(
		VillageShopkeepersMath.waveAngle(K.WaveSeconds, K.WaveSeconds, K.WaveSwings, raise, swing),
		0,
		"end"
	)
	local mid = VillageShopkeepersMath.waveAngle(
		K.WaveSeconds * 0.5,
		K.WaveSeconds,
		K.WaveSwings,
		raise,
		swing
	)
	assert(math.abs(mid - raise) <= swing + 1e-4 and mid > 0, "mid-wave arm is raised")
	assert(VillageShopkeepersMath.nextLine(1, 3) == 2, "next line")
	assert(VillageShopkeepersMath.nextLine(3, 3) == 1, "line wraps")
	assert(VillageShopkeepersMath.nextLine(1, 0) == 1, "empty line list is safe")
	assert(math.abs(VillageShopkeepersMath.sway(0.9, 1.7, K.SwayHz)) <= 1, "sway stays in -1..1")
	print("VillageShopkeepersMath.spec: 3 passed")
end
