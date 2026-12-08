--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["BabyMath.spec"])
]]

local BabyMath = require(script.Parent.BabyMath)
local BabySpecies = require(script.Parent.BabySpecies)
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
		name = "free egg odds sum to 100 and never hatch a Mythic",
		run = function()
			check(BabyMath.ValidateOdds() == 100, "free odds total " .. BabyMath.ValidateOdds())
			local mythic = BabyMath.GetRarity("Mythic")
			check(mythic ~= nil and mythic.Odds == 0, "Mythic exists with Odds 0")
			check(Config.GoldenEgg.Odds.Mythic == nil, "no Mythic in Golden Eggs")
			check(BabyMath.RollEgg(fixedRng(0)) == "Common", "free low edge")
			check(BabyMath.RollEgg(fixedRng(100)) == "Legendary", "free high edge skips Mythic")
			check(BabyMath.RollEgg(fixedRng(99.9999)) == "Legendary", "free near-top edge")
			local rng = Random.new(361)
			for _ = 1, 5000 do
				local rarity, babyId = BabyMath.RollEgg(rng)
				check(rarity ~= "Mythic", "rolled a Mythic")
				check(
					BabyMath.FindBaby(babyId) == BabyMath.GetRarity(rarity),
					"baby matches rarity"
				)
			end
		end,
	},
	{
		name = "per-species chances sum to 100 for free and Golden eggs",
		run = function()
			for _, odds in
				{ BabyMath.FreeOdds(), BabyMath.GoldenOdds(false), BabyMath.GoldenOdds(true) }
			do
				local total, speciesTotal = 0, 0
				for _, entry in odds do
					total += entry.odds
				end
				for _, entry in odds do
					local rarity = BabyMath.GetRarity(entry.id) :: typeof(Config.BabyRarities[1])
					local percent = entry.odds / total * 100
					speciesTotal += BabyMath.SpeciesChance(entry.id, percent) * #rarity.Babies
				end
				check(math.abs(speciesTotal - 100) < 1e-9, "species total " .. speciesTotal)
			end
			check(BabyMath.SpeciesChance("Rare", 10) == 1, "Rare 10% over 10 species is 1% each")
			check(BabyMath.SpeciesChance("Nope", 10) == 0, "unknown rarity")
			local text = BabyMath.OddsLines(BabyMath.FreeOdds())
			check(text:find("Rare 10% · each Blob 1%", 1, true) ~= nil, text)
			check(text:find("Mythic", 1, true) == nil, "Mythic is not on the egg card")
		end,
	},
	{
		name = "54 unique species, each in exactly one rarity and with a look",
		run = function()
			local seen: { [string]: string } = {}
			local count = 0
			for _, rarity in Config.BabyRarities do
				for _, babyId in rarity.Babies do
					check(seen[babyId] == nil, babyId .. " is listed twice")
					seen[babyId] = rarity.Id
					count += 1
					check(BabySpecies[babyId] ~= nil, babyId .. " has a BabySpecies entry")
					check(BabyMath.FindBaby(babyId) == rarity, babyId .. " lookup")
				end
			end
			check(seen[Config.DailyGoal.BabyId] == nil, "goal baby is not in any egg list")
			count += 1
			local looks = 0
			for babyId, species in BabySpecies do
				looks += 1
				check(
					seen[babyId] ~= nil or babyId == Config.DailyGoal.BabyId,
					babyId .. " has a rarity"
				)
				check(species.Anim ~= "" and species.Look ~= "", babyId .. " has a move and a look")
				local unhatchable = babyId == Config.DailyGoal.BabyId or seen[babyId] == "Mythic"
				check(
					(species.How ~= nil) == unhatchable,
					babyId .. " shows a goal only if eggs can't hatch it"
				)
			end
			check(count == 54 and looks == 54, ("%d species, %d looks"):format(count, looks))
			check(BabyMath.FindBaby("Not A Blob") == nil, "unknown species")
		end,
	},
	{
		name = "save migration: every baby that existed before #361 keeps its rarity",
		run = function()
			local before = {
				Dewdrop = "Common",
				Puddle = "Common",
				Sprout = "Common",
				Gumball = "Uncommon",
				Fizzlet = "Uncommon",
				Mochi = "Rare",
				Glimmer = "Rare",
				Bubblebuns = "Epic",
				Starbit = "Epic",
				["Nova Bean"] = "Legendary",
				["Sunbeam Blob"] = "Legendary",
			}
			for babyId, rarityId in before do
				local rarity = BabyMath.FindBaby(babyId)
				check(rarity ~= nil and rarity.Id == rarityId, babyId .. " still " .. rarityId)
			end
		end,
	},
	{
		name = "SlotCount: +1 for a Big Bang, +1 for filled Blob-dex rows, capped",
		run = function()
			local base, rows = Config.BabySlots, Config.BabyDexRowsForSlot
			check(BabyMath.SlotCount(0, 0) == base, "fresh player")
			check(BabyMath.SlotCount(nil, rows - 1) == base, "missing Big Bangs, rows short")
			check(
				BabyMath.SlotCount(1, 0) == math.min(base + 1, Config.BabyMaxFollowers),
				"Big Bang"
			)
			check(
				BabyMath.SlotCount(0, rows) == math.min(base + 1, Config.BabyMaxFollowers),
				"dex rows"
			)
			check(BabyMath.SlotCount(5, 99) == Config.BabyMaxFollowers, "never past the cap")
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
