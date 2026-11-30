--!strict
--[[
Pure standing feeding boosts for the HUD chip (issue #72). Yum Combo lives on the player;
Frenzy and Best Buddies live on the owner's blob only.
]]

local Bonuses = require(script.Parent.Bonuses)

local StandingFeeding = {}

export type OwnBlobAttrs = {
	frenzyMultiplier: number?,
	buddyBonusPercent: number?,
}

export type Input = {
	yumCombo: number?,
	ownBlob: OwnBlobAttrs?,
}

export type BlobCandidate<T> = {
	ownerUserId: number,
	blob: T,
}

-- Same owner match as BonusSources.findBlob uses on tagged plot blobs.
function StandingFeeding.SelectOwnedBlob<T>(candidates: { BlobCandidate<T> }, userId: number): T?
	for _, candidate in candidates do
		if candidate.ownerUserId == userId then
			return candidate.blob
		end
	end
	return nil
end

local function appendOwnBlob(list: { Bonuses.Entry }, attrs: OwnBlobAttrs)
	local frenzy = attrs.frenzyMultiplier
	if typeof(frenzy) == "number" then
		Bonuses.Add(list, "growth", "Feeding Frenzy", frenzy, "add")
	end
	local buddyPercent = attrs.buddyBonusPercent
	if typeof(buddyPercent) == "number" and buddyPercent > 0 then
		Bonuses.Add(list, "coins", "Best Buddies", 1 + buddyPercent / 100, "add")
	end
end

-- Appends Yum Combo, Feeding Frenzy and Best Buddies when their server values are active.
-- `ownBlob` is nil when the owner's plot blob is missing (stranger blob attrs are never used).
function StandingFeeding.Append(list: { Bonuses.Entry }, input: Input)
	local comboCount = input.yumCombo
	if typeof(comboCount) == "number" and comboCount > 0 then
		Bonuses.Add(list, "growth", "Yum Combo", Bonuses.ComboMultiplier(comboCount), "multiply")
	end
	local ownBlob = input.ownBlob
	if ownBlob then
		appendOwnBlob(list, ownBlob)
	end
end

return table.freeze(StandingFeeding)
