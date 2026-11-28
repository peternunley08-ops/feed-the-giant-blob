--!strict
--[[
Worked examples for Bonuses (issue #72). No test runner is installed, so run this from the
Studio command bar:

	require(game.ReplicatedStorage.Shared["Bonuses.spec"])()

It prints "Bonuses.spec: N passed" or errors on the first failure. Nothing requires it in
game code. "old" values are what the integration build paid before this change.
]]

local Bonuses = require(script.Parent.Bonuses)
local Config = require(script.Parent.Config)

type Entry = Bonuses.Entry

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function list(build: ({ Entry }) -> ()): { Entry }
	local entries: { Entry } = {}
	build(entries)
	return entries
end

-- Every source at once: max combo, Snack Storm, Feast, Sprinkle Shower, Comet Cupcake,
-- 4-feeder Frenzy, Best Buddies x3, Golden Hour, Fizzy Soda, 8 Big Bangs, Starry,
-- 3 Legendary babies, Double Coins and Star Sprinkles.
local function everything(entries: { Entry })
	Bonuses.Add(entries, "growth", "Yum Combo", Bonuses.ComboMultiplier(50), "multiply")
	Bonuses.Add(entries, "growth", "Snack Storm", 3, "add")
	Bonuses.Add(entries, "growth", "Giant Feast", 2, "add")
	Bonuses.Add(entries, "growth", "Sprinkle Shower", 2, "add")
	Bonuses.Add(entries, "growth", "Comet Cupcake", 10, "add")
	Bonuses.Add(entries, "growth", "Feeding Frenzy", 2, "add")
	Bonuses.Add(entries, "coins", "Best Buddies", 1.3, "add")
	Bonuses.Add(entries, "coins", "Golden Hour", 2, "add")
	Bonuses.Add(entries, "coins", "Fizzy Soda", 2, "add")
	Bonuses.Add(entries, "coins", "Big Bang", 3, "multiply")
	Bonuses.AddPass(entries, "coins", "Double Coins", 2)
	Bonuses.Add(entries, "pop", "Starry blob", 10, "multiply")
	Bonuses.Add(entries, "pop", "Big Bang", 3, "multiply")
	Bonuses.Add(entries, "pop", "Baby Helpers", 1.6, "multiply")
	Bonuses.AddPass(entries, "pop", "Double Coins", 2)
	Bonuses.Add(entries, "pop", "Star Sprinkles", 2, "add")
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "a single buff pays exactly what it paid before",
		run = function()
			local feast = list(function(e)
				Bonuses.Add(e, "growth", "Giant Feast", 2, "add")
			end)
			eq(Bonuses.Growth(feast), 2, "Feast growth")
			eq(Bonuses.ApplyGrowth(10, feast), 20, "Feast mass (old 10 x 2 = 20)")

			-- A stranger helping with Double Coins: 1 coin x 50% share = 0.5, rounds to 1,
			-- then the pass doubles it to 2 (old: round(0.5) x 2 = 2).
			local double = list(function(e)
				Bonuses.AddPass(e, "coins", "Double Coins", 2)
			end)
			eq(Bonuses.ApplyCoins(1, Config.HelperCoinShare, double), 2, "Double Coins helper")

			-- 2 Big Bangs: 7 coins x 1.5 = 10.5, rounds to 11 (old: round(7 x 1.5) = 11).
			local bigBang = list(function(e)
				Bonuses.Add(e, "coins", "Big Bang", 1.5, "multiply")
			end)
			eq(Bonuses.ApplyCoins(7, 1, bigBang), 11, "Big Bang coins")

			-- A Starry Green blob: 75 x 10 = 750 (old: floor(75 x 10) = 750).
			local starry = list(function(e)
				Bonuses.Add(e, "pop", "Starry blob", 10, "multiply")
			end)
			eq(Bonuses.ApplyPop(75, starry), 750, "Starry POP")

			-- Yum Combo 10 with a Snack Storm: 1.1 x 3 = x3.3, as before.
			local storm = list(function(e)
				Bonuses.Add(e, "growth", "Yum Combo", Bonuses.ComboMultiplier(10), "multiply")
				Bonuses.Add(e, "growth", "Snack Storm", 3, "add")
			end)
			eq(math.round(Bonuses.Growth(storm) * 100), 330, "combo x Storm")
		end,
	},
	{
		name = "Feast + Snack Storm add up: x4, not x6",
		run = function()
			local entries = list(function(e)
				Bonuses.Add(e, "growth", "Giant Feast", 2, "add")
				Bonuses.Add(e, "growth", "Snack Storm", 3, "add")
			end)
			eq(Bonuses.Growth(entries), 4, "Feast + Storm")
			eq(Bonuses.ApplyGrowth(10, entries), 40, "mass (old 60)")
			-- Adding a Sprinkle Shower still counts (old: 2 x 3 x 2 = 12, capped to 8,
			-- so the shower added nothing).
			Bonuses.Add(entries, "growth", "Sprinkle Shower", 2, "add")
			eq(Bonuses.Growth(entries), 5, "Feast + Storm + Shower")
		end,
	},
	{
		name = "a typical big stack stays under every cap",
		run = function()
			-- 1.5 x (1 + 2 + 1 + 1 + 3 + 1) = 13.5 < 15: each buff still adds something.
			local growth = list(function(e)
				Bonuses.Add(e, "growth", "Yum Combo", 1.5, "multiply")
				Bonuses.Add(e, "growth", "Snack Storm", 3, "add")
				Bonuses.Add(e, "growth", "Giant Feast", 2, "add")
				Bonuses.Add(e, "growth", "Sprinkle Shower", 2, "add")
				Bonuses.Add(e, "growth", "Jelly Jumbo", 4, "add")
				Bonuses.Add(e, "growth", "Feeding Frenzy", 2, "add")
			end)
			local result = Bonuses.Resolve("growth", growth)
			eq(result.total, 13.5, "typical growth")
			eq(result.capped, false, "typical growth is not capped")
			-- Bubbly x3, 4 Big Bangs x2, 3 Legendary babies x1.6, Double x2, Sprinkles +100%.
			local pop = list(function(e)
				Bonuses.Add(e, "pop", "Bubbly blob", 3, "multiply")
				Bonuses.Add(e, "pop", "Big Bang", 2, "multiply")
				Bonuses.Add(e, "pop", "Baby Helpers", 1.6, "multiply")
				Bonuses.AddPass(e, "pop", "Double Coins", 2)
				Bonuses.Add(e, "pop", "Star Sprinkles", 2, "add")
			end)
			eq(math.round(Bonuses.Pop(pop) * 10), 384, "typical POP x38.4")
		end,
	},
	{
		name = "everything at once hits each cap",
		run = function()
			local entries = list(everything)
			-- 1.5 x (1 + 2 + 1 + 1 + 9 + 1) = 22.5, capped to 15.
			local growth = Bonuses.Resolve("growth", entries)
			eq(growth.uncapped, 22.5, "growth uncapped")
			eq(growth.total, Config.Bonuses.GrowthCap, "growth capped")
			-- (1 + 0.3 + 1 + 1) x 3 x 2 = 19.8, capped to 16.
			eq(Bonuses.Coins(entries), Config.Bonuses.CoinsCap, "coins capped")
			-- 10 x 3 x 1.6 x 2 x 2 = 192, capped to 60. Rainbow: 800,000 x 30, then x2.
			eq(Bonuses.Pop(entries), Config.Bonuses.PopCap, "POP capped")
			eq(Bonuses.ApplyPop(800000, entries), 48000000, "Rainbow POP payout")
			-- The Nibblet halves growth after the cap: 15 x 0.5.
			Bonuses.Add(entries, "growth", "Nibblet", 0.5, "multiply")
			eq(Bonuses.Growth(entries), 7.5, "Nibblet after the cap")
		end,
	},
	{
		name = "Twin POP leaves out the Star Sprinkles",
		run = function()
			local entries = list(function(e)
				Bonuses.AddPass(e, "pop", "Double Coins", 2)
				Bonuses.Add(e, "pop", "Star Sprinkles", 2, "add")
			end)
			-- Your POP: 75 x 2 (Sprinkles) x 2 (pass) = 300.
			eq(Bonuses.ApplyPop(75, entries), 300, "POP with pass + Sprinkles")
			-- Twin: 25% of 75 x 2 (pass only) = 37 (old: 25% of 300 = 75).
			eq(Bonuses.TwinPop(75, entries), 37, "Twin POP")
		end,
	},
	{
		name = "expired entries, the label and the summary",
		run = function()
			local entries = list(function(e)
				Bonuses.Add(e, "growth", "Giant Feast", 2, "add", 100)
				Bonuses.Add(e, "growth", "Snack Storm", 3, "add", 200)
				Bonuses.AddPass(e, "coins", "Double Coins", 2)
				Bonuses.Add(e, "growth", "Nothing", 1, "add")
			end)
			eq(#entries, 3, "x1 entries are dropped")
			eq(Bonuses.Growth(entries, 150), 3, "the Feast ended at 100")
			local summary = Bonuses.Summarize(entries, 50)
			eq(Bonuses.Label(summary), "Growth ×4 · Coins ×2", "label")
			eq(summary.items[1].effect, "+100% growth", "Feast effect")
			eq(summary.items[3].effect, "×2 coins", "pass effect")
			eq(Bonuses.Label(Bonuses.Summarize({})), "", "no boosts")
			eq(Bonuses.ReadSummary({ growth = "4" }), nil, "bad summary rejected")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("Bonuses.spec '%s' failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("Bonuses.spec: %d passed"):format(#CASES))
end
