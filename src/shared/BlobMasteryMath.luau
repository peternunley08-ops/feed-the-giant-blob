--!strict
-- Blob mastery: a per-species level earned by caring for that Blob. XP needed grows with the
-- rarity rank, so common Blobs level quickly and rarer ones take longer. Pure math; what earns
-- XP (feeding, outfits, quests) is decided by the server later.

local BlobRarity = require(script.Parent.BlobRarity)

local BlobMasteryMath = {}

BlobMasteryMath.MaxLevel = 10
local BASE_XP = 100 -- XP to reach level 1 for a rank-1 (Common) Blob
local LEVEL_GROWTH = 1.35
local RANK_GROWTH = 1.25

-- XP needed to go from level-1 to this level for a species of the given rarity key.
function BlobMasteryMath.XpForLevel(rarityKey: string, level: number): number
	local rarity = BlobRarity.Get(rarityKey)
	if not rarity or level < 1 or level > BlobMasteryMath.MaxLevel then
		return math.huge
	end
	local rank = RANK_GROWTH ^ (rarity.Rank - 1)
	return math.floor(BASE_XP * rank * LEVEL_GROWTH ^ (level - 1) + 0.5)
end

-- Returns (level, xpIntoLevel, xpForNextLevel). At max level the last two are 0.
function BlobMasteryMath.Progress(rarityKey: string, totalXp: number): (number, number, number)
	local level = 0
	local remaining = math.max(0, totalXp)
	while level < BlobMasteryMath.MaxLevel do
		local need = BlobMasteryMath.XpForLevel(rarityKey, level + 1)
		if remaining < need then
			return level, remaining, need
		end
		remaining -= need
		level += 1
	end
	return level, 0, 0
end

return table.freeze(BlobMasteryMath)
