--!strict
-- Baby clothes (#361): which slots a rarity may dress, and whether a value fits a slot.
-- Looks only, never power. The server runs every check here before saving an outfit.
-- An outfit is { [slot]: value }; a missing slot means "nothing / default".

local Config = require(script.Parent.Config)

export type Outfit = { [string]: string | number | boolean }

local Dress = Config.BabyDress

local function inList(list: { { Id: string } }, id: string): boolean
	for _, item in list do
		if item.Id == id then
			return true
		end
	end
	return false
end

local function wholeUpTo(value: any, count: number): boolean
	return typeof(value) == "number" and value % 1 == 0 and value >= 1 and value <= count
end

local BabyDress = {}

function BabyDress.Allows(rarity: string, slot: string): boolean
	local slots = Dress.Slots[rarity]
	return slots ~= nil and table.find(slots, slot) ~= nil
end

-- A real (non-empty) value for the slot. ownsHat says if the player owns a Wardrobe hat id.
function BabyDress.ValidValue(slot: string, value: any, ownsHat: (string) -> boolean): boolean
	if slot == "Hat" then
		return typeof(value) == "string" and ownsHat(value)
	elseif slot == "Face" then
		return typeof(value) == "string" and inList(Dress.Faces, value)
	elseif slot == "Back" then
		return typeof(value) == "string" and inList(Dress.Backs, value)
	elseif slot == "Tint" then
		return wholeUpTo(value, #Dress.Tints)
	elseif slot == "Leash" then
		return wholeUpTo(value, #Dress.LeashColors)
	elseif slot == "NamePrefix" then
		return wholeUpTo(value, #Config.NamePrefixes)
	elseif slot == "NameSuffix" then
		return wholeUpTo(value, #Config.NameSuffixes)
	elseif slot == "Sparkle" then
		return value == false -- only "off" is stored; on is the default
	end
	return false
end

-- The "take it off" value a client sends for a slot.
function BabyDress.IsEmpty(value: any): boolean
	return value == "" or value == 0 or value == true
end

local function indexes(count: number): { any }
	local result: { any } = { 0 }
	for i = 1, count do
		table.insert(result, i)
	end
	return result
end

local function ids(list: { { Id: string } }): { any }
	local result: { any } = { "" }
	for _, item in list do
		table.insert(result, item.Id)
	end
	return result
end

-- Every value the Dress picker cycles through for a slot, starting with "none".
function BabyDress.Options(slot: string, ownsHat: (string) -> boolean): { any }
	if slot == "Hat" then
		local result: { any } = { "" }
		for _, hat in Config.Wardrobe.Hats do
			if ownsHat(hat.Id) then
				table.insert(result, hat.Id)
			end
		end
		return result
	elseif slot == "Face" then
		return ids(Dress.Faces)
	elseif slot == "Back" then
		return ids(Dress.Backs)
	elseif slot == "Tint" then
		return indexes(#Dress.Tints)
	elseif slot == "Leash" then
		return indexes(#Dress.LeashColors)
	elseif slot == "NamePrefix" then
		return indexes(#Config.NamePrefixes)
	elseif slot == "NameSuffix" then
		return indexes(#Config.NameSuffixes)
	elseif slot == "Sparkle" then
		return { true, false }
	end
	return {}
end

local function nameOf(list: { any }, id: any): string
	for _, item in list do
		if item.Id == id then
			return item.Name
		end
	end
	return "?"
end

-- What the picker shows for a value.
function BabyDress.Label(slot: string, value: any): string
	if BabyDress.IsEmpty(value) then
		return if slot == "Sparkle" then "On" else "None"
	elseif slot == "Hat" then
		return nameOf(Config.Wardrobe.Hats, value)
	elseif slot == "Face" then
		return nameOf(Dress.Faces, value)
	elseif slot == "Back" then
		return nameOf(Dress.Backs, value)
	elseif slot == "Tint" then
		return Dress.Tints[value] and Dress.Tints[value].Name or "?"
	elseif slot == "Leash" then
		return Dress.LeashColors[value] and Dress.LeashColors[value].Name or "?"
	elseif slot == "NamePrefix" then
		return Config.NamePrefixes[value] or "?"
	elseif slot == "NameSuffix" then
		return Config.NameSuffixes[value] or "?"
	end
	return if value == false then "Off" else "?"
end

-- Same outfit = same string, whatever order its slots were set in. Pets rebuild when it changes.
function BabyDress.Key(outfit: any): string
	if typeof(outfit) ~= "table" then
		return ""
	end
	local parts = {}
	for slot, value in outfit do
		table.insert(parts, tostring(slot) .. "=" .. tostring(value))
	end
	table.sort(parts)
	return table.concat(parts, ";")
end

-- A fresh, checked copy of saved outfits: only babies the player still owns, only slots their
-- rarity allows, only values that are still valid. Anything else is dropped, never kept.
function BabyDress.Clean(
	outfits: any,
	babies: { { InstanceId: string, Rarity: string } },
	ownsHat: (string) -> boolean
): { [string]: Outfit }
	local result: { [string]: Outfit } = {}
	if typeof(outfits) ~= "table" then
		return result
	end
	for _, baby in babies do
		local saved = outfits[baby.InstanceId]
		if typeof(saved) ~= "table" then
			continue
		end
		local outfit: Outfit = {}
		for slot, value in saved do
			if
				typeof(slot) == "string"
				and BabyDress.Allows(baby.Rarity, slot)
				and BabyDress.ValidValue(slot, value, ownsHat)
			then
				outfit[slot] = value
			end
		end
		if next(outfit) then
			result[baby.InstanceId] = outfit
		end
	end
	return result
end

return table.freeze(BabyDress)
