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
	eq(Offers.BuyCaption(offers[1], false), "x2 left", "two copies left caption")

	local oneSold = Offers.Build(stock, bit32.lshift(1, 0))
	eq(oneSold[1].remaining, 1, "one soda slot bought")
	eq(Offers.BuyCaption(oneSold[1], false), "x1 left", "one copy left caption")

	local allSold = Offers.Build(stock, bit32.bor(bit32.lshift(1, 0), bit32.lshift(1, 2)))
	eq(allSold[1].remaining, 0, "all soda slots bought")
	eq(Offers.BuyCaption(allSold[1], false), "Bought", "sold out caption")

	local single = Offers.Build({ "FizzySoda" }, 0)[1]
	eq(Offers.BuyCaption(single, false), "Buy", "unique snack still says Buy")
	eq(Offers.BuyCaption(nil, false), "Buy", "placeholder row caption")

	print("SnackStandOffers.spec: 11 passed")
end

return run
