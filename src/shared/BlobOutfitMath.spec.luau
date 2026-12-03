--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BlobOutfitMath.spec"])()

local BlobOutfitMath = require(script.Parent.BlobOutfitMath)

return function()
	assert(BlobOutfitMath.HasSlot("king_squish", "Hat"), "King Squish wears a crown")
	assert(not BlobOutfitMath.HasSlot("sprout", "Hat"), "Sprout has no Hat slot")
	assert(not BlobOutfitMath.HasSlot("nope", "Face"), "unknown species has no slots")

	local base = { Face = "glasses" }
	local withHat = BlobOutfitMath.SetItem("king_squish", base, "Hat", "crown")
	assert(withHat and withHat.Hat == "crown" and withHat.Face == "glasses", "hat added")
	assert(base.Hat == nil, "the original outfit is not changed")
	assert(BlobOutfitMath.SetItem("sprout", base, "Hat", "crown") == nil, "no hat on Sprout")
	assert(BlobOutfitMath.SetItem("sprout", base, "Face", "") == nil, "empty item rejected")

	local cleared = BlobOutfitMath.ClearSlot(withHat :: any, "Hat")
	assert(cleared.Hat == nil and cleared.Face == "glasses", "slot cleared")

	local fitted = BlobOutfitMath.FitTo("sprout", { Hat = "crown", Face = "glasses" })
	assert(fitted.Hat == nil and fitted.Face == "glasses", "slots the species lacks are dropped")

	assert(BlobOutfitMath.CleanName("  Party Look ") == "Party Look", "name trimmed")
	assert(BlobOutfitMath.CleanName("   ") == nil, "blank name rejected")
	assert(BlobOutfitMath.CleanName(string.rep("x", 25)) == nil, "long name rejected")
	assert(BlobOutfitMath.CanSaveAnother(4) and not BlobOutfitMath.CanSaveAnother(5), "limit of 5")
	print("BlobOutfitMath.spec: passed")
end
