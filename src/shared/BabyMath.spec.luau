--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["BabyMath.spec"])
]]

local BabyMath = require(script.Parent.BabyMath)
local Config = require(script.Parent.Config)

local function check(condition: boolean, label: string)
	if not condition then
		error(label, 2)
	end
end

-- A stand-in Random whose NextNumber always returns one value.
local function fixedRng(value: number): Random
	return {
		NextNumber = function(_, _min: number, _max: number)
			return value
		end,
		NextInteger = function(_, min: number, _max: number)
			return min
		end,
	} :: any
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "Golden Egg odds sum to exactly 100, with no Commons and only real rarities",
		run = function()
			local total = 0
			for id, odds in Config.GoldenEgg.Odds do
				check(BabyMath.GetRarity(id) ~= nil, id .. " is a BabyRarities id")
				check(odds > 0, id .. " has a positive chance")
				total += odds
			end
			check(total == 100, "odds total " .. total)
			check(Config.GoldenEgg.Odds.Common == nil, "no Commons")
		end,
	},
	{
		name = "every PityEvery-th egg is the pity egg",
		run = function()
			local every = Config.GoldenEgg.PityEvery
			for n = 1, every * 3 do
				check(BabyMath.IsGoldenPity(n) == (n % every == 0), "egg " .. n)
			end
		end,
	},
	{
		name = "normal eggs never hatch Common and land near the shown odds",
		run = function()
			local rng = Random.new(279)
			local counts: { [string]: number } = {}
			local rolls = 20000
			for _ = 1, rolls do
				local rarity, babyId = BabyMath.RollGoldenEgg(rng, 1)
				check(
					BabyMath.FindBaby(babyId) == BabyMath.GetRarity(rarity),
					"baby matches rarity"
				)
				counts[rarity] = (counts[rarity] or 0) + 1
			end
			check(counts.Common == nil, "rolled a Common")
			for id, odds in Config.GoldenEgg.Odds do
				local share = (counts[id] or 0) / rolls * 100
				check(math.abs(share - odds) < 1.5, ("%s %.2f%% vs %g%%"):format(id, share, odds))
			end
		end,
	},
	{
		name = "pity eggs only hatch Epic or Legendary",
		run = function()
			local rng = Random.new(10)
			local every = Config.GoldenEgg.PityEvery
			for n = 1, 2000 do
				local rarity = BabyMath.RollGoldenEgg(rng, n * every)
				check(rarity == "Epic" or rarity == "Legendary", "pity rolled " .. rarity)
			end
		end,
	},
	{
		name = "roll edges: 0 gives the first allowed rarity, the exact total gives the rarest",
		run = function()
			check(BabyMath.RollGoldenEgg(fixedRng(0), 1) == "Uncommon", "normal low edge")
			check(BabyMath.RollGoldenEgg(fixedRng(100), 1) == "Legendary", "normal high edge")
			local pity = Config.GoldenEgg.PityEvery
			check(BabyMath.RollGoldenEgg(fixedRng(0), pity) == "Epic", "pity low edge")
			check(BabyMath.RollGoldenEgg(fixedRng(12), pity) == "Legendary", "pity high edge")
		end,
	},
	{
		name = "PaidRandomAllowed only when the policy answered and allows paid random items",
		run = function()
			check(
				BabyMath.PaidRandomAllowed(true, { ArePaidRandomItemsRestricted = false }),
				"allowed"
			)
			check(
				not BabyMath.PaidRandomAllowed(true, { ArePaidRandomItemsRestricted = true }),
				"restricted"
			)
			check(not BabyMath.PaidRandomAllowed(false, "HTTP error"), "policy call failed")
			check(not BabyMath.PaidRandomAllowed(true, {}), "missing field")
		end,
	},
	{
		name = "GoldenTap requires a second tap within ConfirmSeconds and resets after buying",
		run = function()
			local window = Config.GoldenEgg.ConfirmSeconds
			check(window > 0, "ConfirmSeconds is positive")
			local buy1, until1 = BabyMath.GoldenTap(0, 10)
			check(not buy1, "first tap does not buy")
			check(until1 == 10 + window, "first tap arms confirm window")

			local buy2, until2 = BabyMath.GoldenTap(until1, 10 + window - 0.1)
			check(buy2, "second tap inside window buys")
			check(until2 == 0, "buying resets confirm window")

			local buy3, until3 = BabyMath.GoldenTap(until2, 10 + window)
			check(not buy3, "tap right after buying does not double-buy")
			check(until3 == 10 + 2 * window, "post-buy tap re-arms window")

			local buyExpired, untilExpired = BabyMath.GoldenTap(until3, until3)
			check(not buyExpired, "tap at expiry does not buy")
			check(untilExpired == until3 + window, "expired tap re-arms window")
		end,
	},
	{
		name = "ShouldAutoEquip only fills an empty lineup",
		run = function()
			check(BabyMath.ShouldAutoEquip(0, Config.BabySlots), "first baby follows by default")
			check(not BabyMath.ShouldAutoEquip(1, Config.BabySlots), "existing follower kept")
			check(
				not BabyMath.ShouldAutoEquip(Config.BabySlots, Config.BabySlots),
				"full lineup kept"
			)
			check(not BabyMath.ShouldAutoEquip(0, 0), "no slots, nothing to equip")
		end,
	},
}

for _, case in CASES do
	case.run()
	print("[BabyMath.spec] ok: " .. case.name)
end

return true
