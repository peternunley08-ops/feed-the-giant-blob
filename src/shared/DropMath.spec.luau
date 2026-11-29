--!strict
--[[
Worked examples for DropMath (issue #78). No test runner is installed, so run this from the
Studio command bar:

	require(game.ReplicatedStorage.Shared["DropMath.spec"])()

It prints "DropMath.spec: N passed" or errors on the first failure.
]]

local Config = require(script.Parent.Config)
local BlobMath = require(script.Parent.BlobMath)
local DropMath = require(script.Parent.DropMath)

local settings = Config.SurpriseDrops

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(condition: boolean, label: string)
	if not condition then
		error(label, 2)
	end
end

local function sequence(values: { number }): () -> number
	local index = 0
	return function()
		index = index % #values + 1
		return values[index]
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "odds add up to 100% and follow Config",
		run = function()
			local total = 0
			for index, odds in DropMath.Odds() do
				eq(odds.id, settings.Kinds[index].Id, "order")
				total += odds.percent
			end
			check(math.abs(total - 100) < 1e-6, "total is 100%")
			eq(DropMath.FormatPercent(45), "45%", "whole percent")
			eq(DropMath.FormatPercent(2.5), "2.5%", "one decimal")
			eq(DropMath.GiftSnackPercent(), 50, "gift inside is half snacks")
			-- 1:2 is 33.33% and 66.67%: shown as 33.3% + 66.7% = 100%, not 33.3% + 66.7%
			-- rounded separately to a 99.9% or 100.1% total.
			local split = DropMath.BalancedPercents({ 1, 2 })
			eq(split[1], 33.3, "smaller remainder rounds down")
			eq(split[2], 66.7, "larger remainder gets the spare tenth")
			eq(math.round((split[1] + split[2]) * 10), 1000, "split adds to 100")
			eq(DropMath.BalancedPercents({ 0, 0 })[1], 0, "no weight, no odds")
			check(DropMath.TotalWeight() > 0, "Config weights are positive")
		end,
	},
	{
		name = "rolls land on each kind by weight",
		run = function()
			eq(DropMath.KindForRoll(0), "SnackPile", "lowest roll")
			eq(DropMath.KindForRoll(0.449), "SnackPile", "end of Snack Pile")
			eq(DropMath.KindForRoll(0.45), "CoinBag", "start of Coin Bag")
			eq(DropMath.KindForRoll(0.8), "GiftBox", "start of Gift Box")
			eq(DropMath.KindForRoll(0.97), "GoldenSnack", "start of Golden Snack")
			eq(DropMath.KindForRoll(0.999999), "GoldenSnack", "highest roll")
			eq(DropMath.GiftForRoll(0.2), "SnackPile", "gift snack")
			eq(DropMath.GiftForRoll(0.7), "CoinBag", "gift coins")
			check(DropMath.IsKind("GiftBox") and not DropMath.IsKind("Robux"), "IsKind")
		end,
	},
	{
		name = "rewards scale with the tier",
		run = function()
			eq(DropMath.SnackMass(1000, 1), 1000 * settings.SnackMassShare, "snack share")
			eq(
				DropMath.SnackMass(1000, settings.GiftMultiplier),
				1000 * settings.SnackMassShare * settings.GiftMultiplier,
				"gift snack is bigger"
			)
			-- 6 coins a throw every 1.5 s = 4 coins a second.
			eq(DropMath.CoinBase(6, 1.5, 1), 4 * settings.CoinIncomeSeconds, "coin bag")
			check(
				DropMath.CoinBase(6, 1.5, settings.GiftMultiplier) > DropMath.CoinBase(6, 1.5, 1),
				"gift coins are bigger"
			)
			eq(DropMath.CoinBase(0, 1, 1), 1, "never zero")
			eq(DropMath.CoinBase(5, 0, 1), 1, "bad cooldown")
		end,
	},
	{
		name = "landing spots come from the ring and avoid blockers and edges",
		run = function()
			local ring = { x = 0, z = 0, inner = 8 }
			-- Try 1: angle 0 on the ring's inner edge, (8, 0), sits in the blocker.
			-- Try 2: angle 90 degrees at the outer corner radius, off the landing square.
			-- Try 3: angle 180 degrees on the inner edge, (-8, 0), is free.
			local x, z = DropMath.PickSpot(
				sequence({ 0, 0, 0.25, 1, 0.5, 0 }),
				20,
				20,
				2,
				ring,
				{ { x = 8, z = 0, radius = 3 } }
			)
			check(x ~= nil and math.abs(x + 8) < 1e-9, "free spot x")
			check(z ~= nil and math.abs(z) < 1e-9, "free spot z")
			-- A ring wider than the whole landing square leaves nothing: skip quietly.
			eq(
				DropMath.PickSpot(sequence({ 0.5 }), 20, 20, 2, { x = 0, z = 0, inner = 30 }, {}),
				nil,
				"no free spot"
			)
			eq(DropMath.PickSpot(sequence({ 0.5 }), 2, 2, 3, ring, {}), nil, "pad too small")
			eq(DropMath.BlobRadius(24, 24, true), 12, "a ball's footprint is half its size")
			check(
				math.abs(DropMath.BlobRadius(6, 8, false) - 5) < 1e-9,
				"other shapes: half-diagonal"
			)
		end,
	},
	{
		-- Worked check on the checked-in plot layout (assets/Map/Plots.model.json): a 40x40 pad,
		-- the blob (a 6-stud Ball at scale 1) at its center, the 5x5 POP pad 12 studs to one
		-- side and the 8x8 spawn pad 48 studs out (off the pad). Tier 2 grows to scale 7.
		--
		-- Landing square: 18 studs each way (EdgeMargin 2), corners 25.46 from the center.
		-- Ring inner = blob radius + 2.83 (drop reach) + 1 (BlobClearance).
		--   50% fill: scale 4, radius 12, inner 15.83. About 488 of 1296 sq studs are free
		--     (bands along every side and the corners); ~39% of ring samples land, so the 60
		--     tries essentially never miss.
		--   90% fill: scale 6.4, radius 19.2, inner 23.03. About 26 sq studs are free, all in
		--     the four corners; ~7% of ring samples land, so a cycle finds a spot ~98% of
		--     the time.
		--   Full (scale 7, radius 21, inner 24.83): under 2 sq studs of corner sliver remain.
		--     No drop spawns then anyway (the server waits while the bar is full), and the
		--     sweep removes any drop the blob has grown over. At tier 3 and up the full blob
		--     covers the whole square, PickSpot returns nil and that cycle is skipped quietly.
		name = "drops land on a 40x40 pad at tier 2 at 50% and 90% fill",
		run = function()
			local halfPad, margin = 20, settings.EdgeMargin
			local span = halfPad - margin
			local function padKeepOut(x: number, z: number, size: number): DropMath.Blocker
				local half = math.sqrt(2 * size * size) * 0.5
				return { x = x, z = z, radius = half + DropMath.DropExtent + settings.PadClearance }
			end
			local blockers = { padKeepOut(-12, 0, 5), padKeepOut(48, 0, 8) }
			local function ringAt(tier: number, fill: number): DropMath.Ring
				local scale = BlobMath.Scale(fill * BlobMath.PopMass(tier, 0), tier, 0)
				local size = Config.BlobBaseSize * scale
				local radius = DropMath.BlobRadius(size, size, true)
				return { x = 0, z = 0, inner = DropMath.RingInner(radius) }
			end
			local function landRate(ring: DropMath.Ring): number
				local random = Random.new(78)
				local landed = 0
				local cycles = 400
				for _ = 1, cycles do
					local x, z = DropMath.PickSpot(function()
						return random:NextNumber()
					end, halfPad, halfPad, margin, ring, blockers)
					if x and z then
						landed += 1
						check(math.abs(x) <= span and math.abs(z) <= span, "spot on the pad")
						check(math.sqrt(x * x + z * z) >= ring.inner, "spot clear of the blob")
						for _, blocker in blockers do
							local dx, dz = x - blocker.x, z - blocker.z
							check(
								math.sqrt(dx * dx + dz * dz) >= blocker.radius,
								"spot clear of pads"
							)
						end
					end
				end
				return landed / cycles
			end
			local half = landRate(ringAt(2, 0.5))
			local late = landRate(ringAt(2, 0.9))
			check(half >= 0.99, ("tier 2 at 50%% fill lands %.3f"):format(half))
			check(late >= 0.9, ("tier 2 at 90%% fill lands %.3f"):format(late))
			-- Full size at tier 3 leaves no room: nil, so the server skips that cycle.
			local x = DropMath.PickSpot(
				sequence({ 0.5 }),
				halfPad,
				halfPad,
				margin,
				ringAt(3, 1),
				blockers
			)
			eq(x, nil, "a full tier-3 blob covers the pad")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("DropMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("DropMath.spec: %d passed"):format(#CASES))
end
