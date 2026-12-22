--!strict

local Config = require(script.Parent.Config)

local BabyMath = {}

function BabyMath.GetRarity(rarityId: string)
	for _, rarity in Config.BabyRarities do
		if rarity.Id == rarityId then
			return rarity
		end
	end
	return nil
end

function BabyMath.FindBaby(babyId: string)
	if babyId == Config.DailyGoal.BabyId then
		return BabyMath.GetRarity(Config.DailyGoal.Rarity)
	end
	for _, rarity in Config.BabyRarities do
		if table.find(rarity.Babies, babyId) then
			return rarity
		end
	end
	return nil
end

function BabyMath.ValidateOdds(): number
	local total = 0
	for _, rarity in Config.BabyRarities do
		total += rarity.Odds
	end
	return total
end

local totalWeight = BabyMath.ValidateOdds()

-- Free egg roll. Rarities with Odds 0 (Mythic) are skipped, even at the very top of the range.
function BabyMath.RollEgg(rng: Random): (string, string)
	local roll = rng:NextNumber(0, totalWeight)
	local picked: typeof(Config.BabyRarities[1])? = nil
	for _, rarity in Config.BabyRarities do
		if rarity.Odds > 0 then
			picked = rarity
			if roll < rarity.Odds then
				break
			end
			roll -= rarity.Odds
		end
	end
	assert(picked, "BabyRarities must give at least one rarity a chance")
	return picked.Id, picked.Babies[rng:NextInteger(1, #picked.Babies)]
end

-- Free egg odds in the same { id, odds } shape GoldenOdds returns, for the egg card.
function BabyMath.FreeOdds(): { { id: string, odds: number } }
	local result = {}
	for _, rarity in Config.BabyRarities do
		table.insert(result, { id = rarity.Id, odds = rarity.Odds })
	end
	return result
end

-- Percent chance of one named species, when its rarity has the given percent chance.
function BabyMath.SpeciesChance(rarityId: string, percent: number): number
	local rarity = BabyMath.GetRarity(rarityId)
	return if rarity then percent / #rarity.Babies else 0
end

-- Egg card text (#361): one line per rarity that can hatch, "Rare 10% · each baby 1%".
function BabyMath.OddsLines(odds: { { id: string, odds: number } }): string
	local total = 0
	for _, entry in odds do
		total += entry.odds
	end
	local lines = {}
	for _, entry in odds do
		if entry.odds > 0 then
			local percent = entry.odds / total * 100
			table.insert(
				lines,
				("%s %.3g%% · each baby %.3g%%"):format(
					entry.id,
					percent,
					BabyMath.SpeciesChance(entry.id, percent)
				)
			)
		end
	end
	return table.concat(lines, "\n")
end

-- True when the nth Golden Egg bought (counting from 1) is a guaranteed Epic-or-better one.
function BabyMath.IsGoldenPity(eggNumber: number): boolean
	return eggNumber % Config.GoldenEgg.PityEvery == 0
end

-- Golden Egg odds in BabyRarities order; on a pity egg, rarities below PityMinRarity get 0.
function BabyMath.GoldenOdds(pity: boolean): { { id: string, odds: number } }
	local result = {}
	local allowed = not pity
	for _, rarity in Config.BabyRarities do
		allowed = allowed or rarity.Id == Config.GoldenEgg.PityMinRarity
		table.insert(result, {
			id = rarity.Id,
			odds = if allowed then Config.GoldenEgg.Odds[rarity.Id] or 0 else 0,
		})
	end
	return result
end

function BabyMath.RollGoldenEgg(rng: Random, eggNumber: number): (string, string)
	local odds = BabyMath.GoldenOdds(BabyMath.IsGoldenPity(eggNumber))
	local total = 0
	for _, entry in odds do
		total += entry.odds
	end
	assert(total > 0, "Config.GoldenEgg.Odds must give at least one rarity a chance")
	local roll = rng:NextNumber(0, total)
	local picked = ""
	for _, entry in odds do
		if entry.odds > 0 then
			-- Keeps the last allowed rarity if NextNumber returns exactly the total.
			picked = entry.id
			if roll < entry.odds then
				break
			end
			roll -= entry.odds
		end
	end
	local rarity = BabyMath.GetRarity(picked) :: typeof(Config.BabyRarities[1])
	return rarity.Id, rarity.Babies[rng:NextInteger(1, #rarity.Babies)]
end

-- Two-tap confirm for Golden Egg (#290): first tap arms a window, second tap inside it buys.
function BabyMath.GoldenTap(confirmUntil: number, now: number): (boolean, number)
	if now < confirmUntil then
		return true, 0
	end
	return false, now + Config.GoldenEgg.ConfirmSeconds
end

-- Paid random items (#368): the Golden Egg is random and coins can be bought with Robux, so
-- a player may buy one only when PolicyService answered and does not restrict it. Fails closed.
function BabyMath.PaidRandomAllowed(ok: boolean, info: any): boolean
	return ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false
end

-- Follower slots (#361): BabySlots, +1 after a Big Bang, +1 for BabyDexRowsForSlot filled
-- Blob-dex rows, never more than BabyMaxFollowers.
function BabyMath.SlotCount(bigBangs: any, dexRows: number): number
	local slots = Config.BabySlots
		+ (if typeof(bigBangs) == "number" and bigBangs > 0 then 1 else 0)
		+ (if dexRows >= Config.BabyDexRowsForSlot then 1 else 0)
	return math.min(slots, Config.BabyMaxFollowers)
end

-- Pets follow (#360): a player with no follower gets the new baby equipped for them. Only the
-- empty case, so a player who already picked their lineup keeps it.
function BabyMath.ShouldAutoEquip(equippedCount: number, slots: number): boolean
	return equippedCount == 0 and slots > 0
end

local power = Config.BabyPower

function BabyMath.FeedCount(value: any): number
	if typeof(value) ~= "number" or value % 1 ~= 0 then
		return 0
	end
	return math.clamp(value, 0, (power.MaxLevel - 1) * power.DeliveriesPerLevel)
end

function BabyMath.Level(feedings: number?): number
	return 1 + math.floor(BabyMath.FeedCount(feedings) / power.DeliveriesPerLevel)
end

export type PoweredBaby =
	{ InstanceId: string, Rarity: string, Feedings: number?, Golden: boolean? }
export type MergeBaby = PoweredBaby & { BabyId: string }

-- Only unequipped, regular copies can be used up. The selected baby stays in its slot.
function BabyMath.GoldenDonors(
	owned: { MergeBaby },
	equipped: { string },
	keeper: MergeBaby
): { MergeBaby }
	local donors = {}
	if keeper.Golden then
		return donors
	end
	for _, baby in owned do
		if
			baby.BabyId == keeper.BabyId
			and baby.InstanceId ~= keeper.InstanceId
			and not baby.Golden
			and not table.find(equipped, baby.InstanceId)
		then
			table.insert(donors, baby)
			if #donors == power.GoldenCopies - 1 then
				break
			end
		end
	end
	return donors
end

function BabyMath.Power(baby: PoweredBaby): number
	local base = (power.Rarity :: { [string]: number })[baby.Rarity]
	if not base then
		return 0
	end
	local leveled = base + (BabyMath.Level(baby.Feedings) - 1) * power.PowerPerLevel
	return leveled * (if baby.Golden then power.GoldenMultiplier else 1)
end

function BabyMath.TeamPower(owned: { PoweredBaby }, equipped: { string }): number
	local total = 0
	for _, baby in owned do
		if table.find(equipped, baby.InstanceId) then
			total += BabyMath.Power(baby)
		end
	end
	return total
end

return table.freeze(BabyMath)
