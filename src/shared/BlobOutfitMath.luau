--!strict
-- Pure outfit rules for Blobs: which slots a species has, setting and clearing items without
-- mutating the old outfit, and the limit on saved outfits. Saving, ownership checks and name
-- filtering (TextService) belong to the server; this only decides what is a valid outfit.

local BlobRegistry = require(script.Parent.BlobRegistry)

export type Outfit = { [string]: string } -- slot -> item id

local BlobOutfitMath = {}

BlobOutfitMath.MaxSavedOutfits = 5
BlobOutfitMath.MaxNameLength = 24

function BlobOutfitMath.HasSlot(speciesId: string, slot: string): boolean
	local species = BlobRegistry.Get(speciesId)
	return species ~= nil and table.find(species.Slots, slot) ~= nil
end

-- Returns a new outfit with the item in the slot, or nil when the species has no such slot.
function BlobOutfitMath.SetItem(
	speciesId: string,
	outfit: Outfit,
	slot: string,
	itemId: string
): Outfit?
	if itemId == "" or not BlobOutfitMath.HasSlot(speciesId, slot) then
		return nil
	end
	local nextOutfit = table.clone(outfit)
	nextOutfit[slot] = itemId
	return nextOutfit
end

function BlobOutfitMath.ClearSlot(outfit: Outfit, slot: string): Outfit
	local nextOutfit = table.clone(outfit)
	nextOutfit[slot] = nil
	return nextOutfit
end

-- Drops slots the species does not have, so an outfit made for one species cannot carry
-- a hat onto a species without a Hat slot.
function BlobOutfitMath.FitTo(speciesId: string, outfit: Outfit): Outfit
	local fitted: Outfit = {}
	for slot, itemId in outfit do
		if BlobOutfitMath.HasSlot(speciesId, slot) then
			fitted[slot] = itemId
		end
	end
	return fitted
end

-- A saved outfit name: trimmed, non-empty, at most MaxNameLength characters. Returns nil
-- when unusable. The server still runs it through Roblox text filtering before showing it.
function BlobOutfitMath.CleanName(name: string): string?
	local trimmed = string.match(name, "^%s*(.-)%s*$") or ""
	if trimmed == "" or #trimmed > BlobOutfitMath.MaxNameLength then
		return nil
	end
	return trimmed
end

function BlobOutfitMath.CanSaveAnother(savedCount: number): boolean
	return savedCount < BlobOutfitMath.MaxSavedOutfits
end

return table.freeze(BlobOutfitMath)
