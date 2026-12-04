--!strict
-- Blob Babies species looks (#361). Every baby shares one body (a round glossy jelly blob with
-- dot eyes and a smile); a species is its colour, a one-line look and a signature move.
-- Which rarity a species is, and whether eggs can hatch it, lives in Config.BabyRarities.
-- Never rename or remove a species, or move it to another rarity: saves store the name.

export type Species = { Color: Color3, Anim: string, Look: string, How: string? }

local function s(r: number, g: number, b: number, anim: string, look: string): Species
	return table.freeze({ Color = Color3.fromRGB(r, g, b), Anim = anim, Look = look })
end

-- A baby no egg can hatch: How is the goal shown on its Babies book tile.
local function goal(
	r: number,
	g: number,
	b: number,
	anim: string,
	look: string,
	how: string
): Species
	return table.freeze({ Color = Color3.fromRGB(r, g, b), Anim = anim, Look = look, How = how })
end

local species: { [string]: Species } = {
	-- Common
	Dewdrop = s(170, 220, 255, "Wobble", "Clear water-drop blob with a shine"),
	Puddle = s(110, 180, 255, "Squash", "Flat, wide sky-blue blob"),
	Sprout = s(120, 210, 110, "Spin", "Green blob with a two-leaf sprout on top"),
	Pebbleberry = s(120, 140, 170, "Roll", "Grey-blue blob with darker speckles"),
	Toastie = s(210, 150, 80, "Pop", "Golden-brown, slightly square"),
	Mossbun = s(110, 170, 90, "Shake", "Soft green with a fuzzy moss top"),
	Drizzle = s(180, 215, 240, "Wobble", "Pale blue with a tiny rain cloud above"),
	Crumb = s(225, 200, 160, "Shake", "Beige with cookie crumbs stuck on"),
	["Pudding Pip"] = s(245, 225, 180, "Jiggle", "Cream body with a caramel top"),
	Bloop = s(170, 240, 80, "Hop", "Plain lime green, extra glossy"),
	Snackle = s(250, 160, 70, "Squash", "Orange with a tiny cracker in its mouth"),
	Marshmallo = s(250, 250, 245, "Squash", "White, puffy, square-ish"),
	Teacup = s(160, 230, 200, "Spin", "Mint blob sitting in a tiny teacup"),
	Lintball = s(200, 200, 205, "Pulse", "Fuzzy light grey"),
	-- Uncommon
	Gumball = s(230, 60, 80, "Hop", "Glossy red with candy dots"),
	Fizzlet = s(255, 160, 60, "Float", "Soda-orange with rising bubbles"),
	Waffleby = s(230, 180, 90, "Jiggle", "Golden with a waffle-grid pattern"),
	Sorbetto = s(250, 190, 220, "Squash", "Two-scoop pastel swirl"),
	Picklet = s(120, 170, 70, "Shake", "Bumpy pickle green"),
	Kettlebop = s(170, 200, 225, "Pulse", "Silver-blue with a steam puff"),
	Bramble = s(140, 90, 180, "Hop", "Purple with a blackberry crown"),
	Lilypad = s(90, 170, 100, "Hop", "Pond green sitting on a lily pad"),
	["Cocoa Drop"] = s(120, 80, 55, "Wobble", "Chocolate brown with a marshmallow"),
	Zigzag = s(250, 220, 60, "Shake", "Yellow with black zigzag stripes"),
	Sneezle = s(255, 200, 170, "Pulse", "Pink-nosed peach blob"),
	Cloudlet = s(245, 245, 255, "Float", "White, wispy edges"),
	-- Rare
	Mochi = s(255, 235, 240, "Stretch", "Soft white with a pink dusting"),
	Glimmer = s(235, 240, 250, "Pulse", "Pearl blob with a moving shine"),
	Prismo = s(220, 240, 255, "Spin", "Clear blob that splits light into colours"),
	["Lava Lump"] = s(255, 130, 60, "Pulse", "Warm orange with slow glowing bubbles"),
	Snowglobe = s(200, 230, 255, "Shake", "Blob inside a glass dome with snow"),
	Zapple = s(150, 220, 90, "Pop", "Apple-green with a tiny spark"),
	Moonmelon = s(250, 240, 160, "Spin", "Pale yellow, crescent-shaped stripe"),
	Sugarcube = s(250, 250, 250, "Tumble", "Cube-shaped, sugar sparkle"),
	Tidepool = s(60, 160, 210, "Wobble", "Sea-blue with a tiny starfish"),
	Pinwheel = s(255, 120, 150, "Spin", "Candy-striped with a pinwheel hat"),
	-- Epic
	Bubblebuns = s(130, 200, 255, "Float", "Bubble-blue with two round buns on top"),
	Starbit = s(255, 210, 80, "Pop", "Gold star-speckled blob"),
	Auroraloo = s(60, 70, 110, "Pulse", "Dark blob with green-to-pink light waves"),
	Tickety = s(200, 160, 80, "Hop", "Brass blob with a little clock face"),
	Geodie = s(140, 120, 130, "Pulse", "Rocky shell cracked open to show gems"),
	Kitewing = s(130, 190, 250, "Float", "Sky blob with paper kite wings"),
	Lanternlee = s(255, 180, 100, "Float", "Warm glow from inside, paper-lantern lines"),
	Rumbles = s(110, 115, 130, "Pop", "Storm-grey with a tiny thundercloud"),
	-- Legendary (Sunbeam Blob is the 28-day goal baby, never in eggs)
	["Nova Bean"] = s(255, 240, 180, "Pulse", "Bean-shaped with a bright star core"),
	["Sunbeam Blob"] = goal(
		255,
		210,
		70,
		"Spin",
		"Sunny gold with soft rays",
		"Finish the 28-day goal"
	),
	Rainbowl = s(255, 150, 200, "Tumble", "Rainbow-striped blob in a cereal bowl"),
	Orbiton = s(120, 130, 220, "Spin", "Planet blob with a little ring"),
	Moonjelly = s(200, 180, 255, "Float", "Glowing see-through jelly, soft tendrils"),
	["Sundae Supreme"] = s(255, 230, 220, "Hop", "Blob on top of a sundae with a cherry"),
	-- Mythic (free goals only, never from eggs or Robux)
	["Gloopstar Jr"] = goal(
		120,
		90,
		220,
		"Spin",
		"Small starry blob with four coloured shards",
		"Finish a task in all 4 hub areas"
	),
	["Bitty Bang"] = goal(
		255,
		120,
		200,
		"Pulse",
		"Tiny dot that swells into a blob",
		"Do your 3rd Big Bang"
	),
	Everbloom = goal(
		250,
		170,
		210,
		"Spin",
		"Flower-crowned blob that changes season",
		"Fill 50 species in this book"
	),
	Greatling = goal(
		120,
		200,
		140,
		"Hop",
		"Mini Great Gloop with earmuffs",
		"Help POP the Great Gloop 10 times"
	),
}

return table.freeze(species)
