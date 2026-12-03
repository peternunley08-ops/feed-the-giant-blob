--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BlobRarity.spec"])()

local BlobRarity = require(script.Parent.BlobRarity)

return function()
	local list = BlobRarity.List()
	assert(#list == 8, "eight rarity classes")
	local total = 0
	local icons: { [string]: boolean } = {}
	for index, rarity in list do
		assert(rarity.Rank == index, rarity.Key .. " rank follows list order")
		assert(BlobRarity.Get(rarity.Key) == rarity, rarity.Key .. " is looked up by key")
		assert(rarity.Icon ~= "" and not icons[rarity.Icon], rarity.Key .. " has its own icon")
		icons[rarity.Icon] = true
		assert(rarity.Description ~= "" and rarity.Discovery ~= "", rarity.Key .. " has text")
		total += rarity.SpeciesCount
	end
	assert(total == 60, "tiers add up to 60 species")
	assert(BlobRarity.Get("Nope") == nil, "unknown key is nil")
	print("BlobRarity.spec: passed")
end
