--!strict
-- The eight Blob rarity classes. Rarity is told by name, icon and rank as well as color, so
-- nobody has to rely on color alone. Unlock paths are deterministic proposals (no Robux odds);
-- the owner can reword them.

export type Rarity = {
	Key: string,
	Rank: number,
	Name: string,
	Color: Color3,
	Icon: string,
	Description: string,
	Discovery: string,
	SpeciesCount: number, -- target size of this tier in BlobRegistry
}

local BlobRarity = {}

local LIST: { Rarity } = {
	{
		Key = "Common",
		Rank = 1,
		Name = "Common",
		Color = Color3.fromRGB(150, 190, 150),
		Icon = "\u{1F331}",
		Description = "Approachable, familiar and simple.",
		Discovery = "Meet them by feeding your Blob and wandering the home areas.",
		SpeciesCount = 12,
	},
	{
		Key = "Uncommon",
		Rank = 2,
		Name = "Uncommon",
		Color = Color3.fromRGB(90, 200, 120),
		Icon = "\u{1F343}",
		Description = "More distinctive shapes and personalities.",
		Discovery = "Complete early area objectives.",
		SpeciesCount = 10,
	},
	{
		Key = "Rare",
		Rank = 3,
		Name = "Rare",
		Color = Color3.fromRGB(80, 150, 255),
		Icon = "\u{1F4A7}",
		Description = "Recognizable, specialized themes.",
		Discovery = "Finish area collections and exploration goals.",
		SpeciesCount = 10,
	},
	{
		Key = "Epic",
		Rank = 4,
		Name = "Epic",
		Color = Color3.fromRGB(170, 100, 255),
		Icon = "\u{1F52E}",
		Description = "Strong visual identity and unique animations.",
		Discovery = "Reach Blobdex collection milestones.",
		SpeciesCount = 8,
	},
	{
		Key = "Legendary",
		Rank = 5,
		Name = "Legendary",
		Color = Color3.fromRGB(255, 190, 50),
		Icon = "\u{1F451}",
		Description = "Memorable characters with elaborate customization.",
		Discovery = "Complete a legendary quest line.",
		SpeciesCount = 7,
	},
	{
		Key = "Mythic",
		Rank = 6,
		Name = "Mythic",
		Color = Color3.fromRGB(255, 90, 140),
		Icon = "\u{1F308}",
		Description = "Unusual designs tied to the world.",
		Discovery = "Uncover world secrets and hidden quest chains.",
		SpeciesCount = 6,
	},
	{
		Key = "Celestial",
		Rank = 7,
		Name = "Celestial",
		Color = Color3.fromRGB(90, 220, 255),
		Icon = "\u{2B50}",
		Description = "Cosmic and extraordinary.",
		Discovery = "Light the Gloopstar shards and reach celestial milestones.",
		SpeciesCount = 4,
	},
	{
		Key = "Origin",
		Rank = 8,
		Name = "Origin",
		Color = Color3.fromRGB(255, 240, 200),
		Icon = "\u{1F30D}",
		Description = "Tied to the world's history and its biggest accomplishments.",
		Discovery = "Finish the world's greatest achievements.",
		SpeciesCount = 3,
	},
}

local BY_KEY: { [string]: Rarity } = {}
for _, rarity in LIST do
	BY_KEY[rarity.Key] = rarity
end

-- Lowest rank first.
function BlobRarity.List(): { Rarity }
	return LIST
end

function BlobRarity.Get(key: string): Rarity?
	return BY_KEY[key]
end

return table.freeze(BlobRarity)
