--!strict
-- Pure Blobdex logic: which species show, in what state, with which filters and search.
-- Undiscovered species show a silhouette and "???" so the name never leaks through search;
-- their hint says how to find them. Nothing here reads saves: callers pass the discovered ids.

local BlobRegistry = require(script.Parent.BlobRegistry)

export type Entry = {
	Species: BlobRegistry.Species,
	Discovered: boolean,
	ShownName: string,
	Hint: string,
}

export type Filter = {
	Rarity: string?,
	Habitat: string?,
	Status: string?, -- "All" (default), "Discovered", "Undiscovered"
	Search: string?,
}

local BlobdexView = {}

local function matches(species: BlobRegistry.Species, discovered: boolean, filter: Filter): boolean
	if filter.Rarity and species.Rarity ~= filter.Rarity then
		return false
	end
	if filter.Habitat and species.Habitat ~= filter.Habitat then
		return false
	end
	if filter.Status == "Discovered" and not discovered then
		return false
	end
	if filter.Status == "Undiscovered" and discovered then
		return false
	end
	local search = filter.Search
	if search and search ~= "" then
		-- Hidden species cannot be found by name.
		return discovered
			and string.find(string.lower(species.Name), string.lower(search), 1, true) ~= nil
	end
	return true
end

-- discoveredIds: set of species ids the player has found. Keeps Blobdex order.
function BlobdexView.Entries(discoveredIds: { [string]: boolean }, filter: Filter?): { Entry }
	local active = filter or {}
	local entries: { Entry } = {}
	for _, species in BlobRegistry.List() do
		local discovered = discoveredIds[species.Id] == true
		if matches(species, discovered, active) then
			table.insert(entries, {
				Species = species,
				Discovered = discovered,
				ShownName = if discovered then species.Name else "???",
				Hint = if discovered then species.Description else species.Discovery,
			})
		end
	end
	return entries
end

-- Returns (found, total) overall, or for one rarity key.
function BlobdexView.Progress(
	discoveredIds: { [string]: boolean },
	rarity: string?
): (number, number)
	local found, total = 0, 0
	for _, species in BlobRegistry.List() do
		if not rarity or species.Rarity == rarity then
			total += 1
			if discoveredIds[species.Id] == true then
				found += 1
			end
		end
	end
	return found, total
end

return table.freeze(BlobdexView)
