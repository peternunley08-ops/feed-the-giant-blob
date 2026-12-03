--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BlobMasteryMath.spec"])()

local BlobMasteryMath = require(script.Parent.BlobMasteryMath)

return function()
	assert(BlobMasteryMath.XpForLevel("Common", 1) == 100, "level 1 costs 100 for Common")
	assert(
		BlobMasteryMath.XpForLevel("Legendary", 1) > BlobMasteryMath.XpForLevel("Common", 1),
		"rarer Blobs need more XP"
	)
	assert(
		BlobMasteryMath.XpForLevel("Common", 3) > BlobMasteryMath.XpForLevel("Common", 2),
		"later levels cost more"
	)
	assert(BlobMasteryMath.XpForLevel("Nope", 1) == math.huge, "unknown rarity")
	assert(BlobMasteryMath.XpForLevel("Common", 11) == math.huge, "past max level")

	local level, into, need = BlobMasteryMath.Progress("Common", 0)
	assert(level == 0 and into == 0 and need == 100, "fresh Blob")
	level, into, need = BlobMasteryMath.Progress("Common", 150)
	assert(level == 1 and into == 50 and need == 135, "50 XP into level 2")
	level, into, need = BlobMasteryMath.Progress("Common", -5)
	assert(level == 0 and into == 0, "negative XP counts as zero")
	level, into, need = BlobMasteryMath.Progress("Common", 1e9)
	assert(level == 10 and into == 0 and need == 0, "capped at max level")
	print("BlobMasteryMath.spec: passed")
end
