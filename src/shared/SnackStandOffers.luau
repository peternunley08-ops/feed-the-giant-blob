--!strict

export type Offer = {
	id: string,
	slot: number,
	remaining: number,
	copies: number,
}

local SnackStandOffers = {}

function SnackStandOffers.Build(stock: { string }, boughtMask: number): { Offer }
	type Accum = { id: string, slot: number, remaining: number, copies: number }
	local byId: { [string]: Accum } = {}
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

function SnackStandOffers.BuyCaption(offer: Offer?, bagFull: boolean): string
	if not offer or offer.remaining == 0 then
		return "Bought"
	end
	if bagFull then
		return "Bag Full"
	end
	if offer.copies > 1 then
		return string.format("x%d left", offer.remaining)
	end
	return "Buy"
end

return table.freeze(SnackStandOffers)
