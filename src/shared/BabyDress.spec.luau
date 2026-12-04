--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["BabyDress.spec"])()

local BabyDress = require(script.Parent.BabyDress)
local Config = require(script.Parent.Config)

local function ownsCrown(id: string): boolean
	return id == "Crown"
end

return function()
	-- Slots grow with rarity, and every rarity can at least wear a hat.
	for _, rarity in Config.BabyRarities do
		assert(BabyDress.Allows(rarity.Id, "Hat"), rarity.Id .. " should allow a hat")
	end
	assert(not BabyDress.Allows("Common", "Tint"), "Common is hat only")
	assert(BabyDress.Allows("Uncommon", "Tint"), "Uncommon gets tints")
	assert(BabyDress.Allows("Epic", "Leash"), "Epic picks a leash colour")
	assert(BabyDress.Allows("Legendary", "NamePrefix"), "Legendary gets a name tag")
	assert(not BabyDress.Allows("Mythic", "Leash"), "Mythic keeps its own leash")
	assert(not BabyDress.Allows("Mythic", "Sparkle"), "Mythic keeps its own aura")
	assert(not BabyDress.Allows("Nope", "Hat"), "unknown rarity allows nothing")

	-- Values: owned hats only, list ids only, whole indexes in range, no free text.
	assert(BabyDress.ValidValue("Hat", "Crown", ownsCrown), "owned hat")
	assert(not BabyDress.ValidValue("Hat", "ChefHat", ownsCrown), "unowned hat")
	assert(BabyDress.ValidValue("Face", Config.BabyDress.Faces[1].Id, ownsCrown), "face id")
	assert(not BabyDress.ValidValue("Face", "Anything", ownsCrown), "unknown face")
	assert(BabyDress.ValidValue("Tint", #Config.BabyDress.Tints, ownsCrown), "last tint")
	assert(
		not BabyDress.ValidValue("Tint", #Config.BabyDress.Tints + 1, ownsCrown),
		"tint past end"
	)
	assert(not BabyDress.ValidValue("Tint", 1.5, ownsCrown), "fractional tint")
	assert(not BabyDress.ValidValue("NamePrefix", "Sir", ownsCrown), "names are indexes, not text")
	assert(BabyDress.ValidValue("Sparkle", false, ownsCrown), "sparkle off")
	assert(not BabyDress.ValidValue("Sparkle", true, ownsCrown), "on is the default, not stored")
	assert(
		BabyDress.IsEmpty("") and BabyDress.IsEmpty(0) and BabyDress.IsEmpty(true),
		"clear values"
	)

	-- Every picker option is either "take it off" or a value the server accepts, with a label.
	for _, slot in Config.BabyDress.Slots.Legendary do
		local options = BabyDress.Options(slot, ownsCrown)
		assert(#options >= 2, slot .. " needs a choice")
		assert(BabyDress.IsEmpty(options[1]), slot .. " starts with none")
		for i, value in options do
			assert(i == 1 or BabyDress.ValidValue(slot, value, ownsCrown), slot .. " bad option")
			assert(BabyDress.Label(slot, value) ~= "?", slot .. " option has no label")
		end
	end
	assert(
		BabyDress.Key({ Hat = "Crown", Tint = 1 }) == BabyDress.Key({ Tint = 1, Hat = "Crown" }),
		"key order"
	)
	assert(BabyDress.Key(nil) == "" and BabyDress.Key({}) == "", "no outfit key")

	-- Save migration: an old save has no outfits at all and loads as empty.
	local babies = {
		{ InstanceId = "a", Rarity = "Common" },
		{ InstanceId = "m", Rarity = "Mythic" },
	}
	assert(next(BabyDress.Clean(nil, babies, ownsCrown)) == nil, "missing field loads empty")
	local saved = {
		a = { Hat = "Crown", Tint = 2 }, -- Common cannot tint: tint dropped, hat kept
		m = { Leash = 1, Hat = "ChefHat" }, -- Mythic leash locked, hat not owned: all dropped
		gone = { Hat = "Crown" }, -- baby no longer owned
	}
	local clean = BabyDress.Clean(saved, babies, ownsCrown)
	assert(clean.a and clean.a.Hat == "Crown" and clean.a.Tint == nil, "Common keeps only its hat")
	assert(clean.m == nil and clean.gone == nil, "invalid and orphan outfits dropped")
	assert(saved.a.Tint == 2, "Clean must not change the saved table")
end
