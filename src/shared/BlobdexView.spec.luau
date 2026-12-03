--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BlobdexView.spec"])()

local BlobdexView = require(script.Parent.BlobdexView)

return function()
	local found: { [string]: boolean } = { sprout = true, king_squish = true }

	local all = BlobdexView.Entries(found)
	assert(#all == 60, "all 60 show with no filter")
	assert(all[1].Discovered and all[1].ShownName == "Sprout", "found species show their name")
	assert(not all[2].Discovered and all[2].ShownName == "???", "hidden species show ???")
	assert(all[2].Hint ~= "" and all[2].Hint ~= all[2].Species.Description, "hint is the unlock")

	local legendary = BlobdexView.Entries(found, { Rarity = "Legendary" })
	assert(#legendary == 7, "rarity filter")
	assert(#BlobdexView.Entries(found, { Status = "Discovered" }) == 2, "status filter")
	assert(#BlobdexView.Entries(found, { Status = "Undiscovered" }) == 58, "undiscovered filter")
	assert(#BlobdexView.Entries(found, { Habitat = "Everywhere" }) == 4, "habitat filter")

	-- Search finds found species by part of the name, case-insensitively, but never hidden ones.
	assert(#BlobdexView.Entries(found, { Search = "SPR" }) == 1, "search is case-insensitive")
	assert(
		#BlobdexView.Entries(found, { Search = "pebbi" }) == 0,
		"hidden names are not searchable"
	)
	assert(#BlobdexView.Entries(found, { Search = "" }) == 60, "empty search shows all")

	local count, total = BlobdexView.Progress(found)
	assert(count == 2 and total == 60, "overall progress")
	local legendFound, legendTotal = BlobdexView.Progress(found, "Legendary")
	assert(legendFound == 1 and legendTotal == 7, "rarity progress")
	print("BlobdexView.spec: passed")
end
