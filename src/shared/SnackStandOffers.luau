--!strict

local MegaPopMath = require(script.Parent.MegaPopMath)

export type Offer = {
	id: string,
	slot: number,
	remaining: number,
	copies: number,
}

local SnackStandOffers = {}

function SnackStandOffers.Build(stock: { string }, boughtMask: number): { Offer }
	local byId: { [string]: Offer } = {}
	local offers: { Offer } = {}
	for index, id in stock do
		local bought = bit32.band(boughtMask, bit32.lshift(1, index - 1)) ~= 0
		local offer = byId[id]
		if not offer then
			offer = { id = id, slot = index, remaining = 0, copies = 0 }
			byId[id] = offer
			table.insert(offers, offer)
		end
		offer.copies += 1
		if not bought then
			if offer.remaining == 0 then
				offer.slot = index
			end
			offer.remaining += 1
		end
	end
	return offers
end

function SnackStandOffers.BuyCaption(offer: Offer?, bagFull: boolean, needMore: number?): string
	if not offer then
		return "Buy"
	end
	if offer.remaining == 0 then
		return "Bought"
	end
	if bagFull then
		return "Bag Full"
	end
	if needMore and needMore > 0 then
		return "Need " .. MegaPopMath.Commas(needMore) .. " more"
	end
	return "Buy"
end

-- Shown after the price for a snack with more than one copy, e.g. " (2 left)".
function SnackStandOffers.LeftNote(offer: Offer?): string
	if not offer or offer.copies <= 1 or offer.remaining == 0 then
		return ""
	end
	return string.format(" (%d left)", offer.remaining)
end

return table.freeze(SnackStandOffers)
