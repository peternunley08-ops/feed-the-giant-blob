--!strict
--[[
Run from Studio command bar:

	require(game.ReplicatedStorage.Shared["SnackStandOffers.spec"])()
]]

local Offers = require(script.Parent.SnackStandOffers)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function run()
	local stock = { "FizzySoda", "StarSprinkles", "FizzySoda", "CometCupcake" }
	local offers = Offers.Build(stock, 0)
	eq(#offers, 3, "unique offer count")
	eq(offers[1].id, "FizzySoda", "first offer id")
	eq(offers[1].copies, 2, "duplicate copies tracked")
	eq(offers[1].remaining, 2, "both soda slots available")
	eq(Offers.BuyCaption(offers[1], false), "Buy", "copies left still says Buy")
	eq(Offers.LeftNote(offers[1]), " (2 left)", "two copies left note")

	local oneSold = Offers.Build(stock, bit32.lshift(1, 0))
	eq(oneSold[1].remaining, 1, "one soda slot bought")
	eq(Offers.LeftNote(oneSold[1]), " (1 left)", "one copy left note")

	local allSold = Offers.Build(stock, bit32.bor(bit32.lshift(1, 0), bit32.lshift(1, 2)))
	eq(allSold[1].remaining, 0, "all soda slots bought")
	eq(Offers.BuyCaption(allSold[1], false), "Bought", "sold out caption")
	eq(Offers.LeftNote(allSold[1]), "", "sold out has no note")

	local single = Offers.Build({ "FizzySoda" }, 0)[1]
	eq(Offers.BuyCaption(single, false), "Buy", "unique snack still says Buy")
	eq(
		Offers.BuyCaption(single, false, 1250),
		"Need 1,250 more",
		"unaffordable snack shows Need N more"
	)
	eq(
		Offers.BuyCaption(single, true, 50),
		"Bag Full",
		"full bag takes precedence over Need N more"
	)
	eq(
		Offers.BuyCaption(allSold[1], false, 50),
		"Bought",
		"sold out takes precedence over Need N more"
	)
	eq(Offers.BuyCaption(nil, false), "Buy", "placeholder row caption")
	eq(Offers.LeftNote(single), "", "unique snack has no note")

	assert(Offers.JustBought(7, 1, 7, 3), "new bit in same window is a buy")
	assert(not Offers.JustBought(7, 3, 7, 3), "same mask is not a buy")
	assert(not Offers.JustBought(7, 3, 8, 1), "new stock window is not a buy")
	assert(not Offers.JustBought(nil, nil, 7, 1), "first sync after join is not a buy")

	print("SnackStandOffers.spec: 21 passed")
end

return run
