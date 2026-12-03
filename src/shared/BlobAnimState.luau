--!strict
-- One place that decides which mood a blob shows. BlobLife drives the owner's Giant Blob with
-- it today; followers and Blobdex previews can reuse it so every Blob reads the same way.
--
-- Priority, highest first: Celebrate (tier-up party), Bite (the chomp snap), Anticipate
-- (food in flight), Satisfied (the lingering smile), Idle (breathing, fullness shows).

export type State = "Celebrate" | "Bite" | "Anticipate" | "Satisfied" | "Idle"

local BlobAnimState = {}

function BlobAnimState.Pick(
	celebrating: boolean,
	sinceBite: number,
	biteCloseSeconds: number,
	satisfiedSeconds: number,
	foodOpen: number
): State
	if celebrating then
		return "Celebrate"
	elseif sinceBite < biteCloseSeconds then
		return "Bite"
	elseif foodOpen > 0 then
		return "Anticipate"
	elseif sinceBite < satisfiedSeconds then
		return "Satisfied"
	end
	return "Idle"
end

return table.freeze(BlobAnimState)
