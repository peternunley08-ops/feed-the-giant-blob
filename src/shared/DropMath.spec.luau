--!strict
--[[
Worked examples for DropMath (issue #78). No test runner is installed, so run this from the
Studio command bar:

	require(game.ReplicatedStorage.Shared["DropMath.spec"])()

It prints "DropMath.spec: N passed" or errors on the first failure.
]]

local Config = require(script.Parent.Config)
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
		name = "landing spots avoid blockers and edges",
		run = function()
			-- The first try (centre) is blocked by the blob; the second is free.
			local x, z = DropMath.PickSpot(
				sequence({ 0.5, 0.5, 0.9, 0.1 }),
				20,
				20,
				3,
				{ { x = 0, z = 0, radius = 8 } }
			)
			check(x ~= nil and math.abs(x - (0.9 * 2 - 1) * 17) < 1e-9, "free spot x")
			check(z ~= nil and math.abs(z - (0.1 * 2 - 1) * 17) < 1e-9, "free spot z")
			local none =
				DropMath.PickSpot(sequence({ 0.5 }), 20, 20, 3, { { x = 0, z = 0, radius = 100 } })
			eq(none, nil, "no free spot")
			eq(DropMath.PickSpot(sequence({ 0.5 }), 2, 2, 3, {}), nil, "pad too small")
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
