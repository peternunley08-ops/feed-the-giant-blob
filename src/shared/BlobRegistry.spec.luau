--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BlobRegistry.spec"])()

local BlobRarity = require(script.Parent.BlobRarity)
local BlobRegistry = require(script.Parent.BlobRegistry)

return function()
	local list = BlobRegistry.List()
	assert(#list == 60, "sixty species, got " .. #list)

	local seen: { [string]: boolean } = {}
	local names: { [string]: boolean } = {}
	for index, species in list do
		assert(not seen[species.Id], "duplicate id " .. species.Id)
		assert(not names[species.Name], "duplicate name " .. species.Name)
		seen[species.Id] = true
		names[species.Name] = true
		assert(species.DexOrder == index, species.Id .. " dex order follows list order")
		assert(BlobRegistry.Get(species.Id) == species, species.Id .. " is looked up by id")
		assert(species.Id:match("^[a-z_]+$"), species.Id .. " id is stable lowercase")
		assert(BlobRarity.Get(species.Rarity), species.Id .. " has a real rarity")
		for _, field in
			{
				species.Name,
				species.Description,
				species.Lore,
				species.Discovery,
				species.Habitat,
				species.Personality,
				species.AnimationProfile,
			}
		do
			assert(field ~= "", species.Id .. " has empty text")
		end
		assert(#species.Slots >= 2, species.Id .. " has customization slots")
	end

	for _, rarity in BlobRarity.List() do
		local count = #BlobRegistry.ByRarity(rarity.Key)
		assert(count == rarity.SpeciesCount, rarity.Key .. " has " .. count .. " species")
	end

	-- The list runs from Common to Origin.
	local lastRank = 0
	for _, species in list do
		local rank = (BlobRarity.Get(species.Rarity) :: BlobRarity.Rarity).Rank
		assert(rank >= lastRank, species.Id .. " is out of rarity order")
		lastRank = rank
	end
	assert(BlobRegistry.Get("everblob") ~= nil and BlobRegistry.Get("nope") == nil, "lookup")
	print("BlobRegistry.spec: 60 species passed")
end
