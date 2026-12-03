--!strict
-- Self-check for Worlds v1 prices, multipliers, unlock order and gate zones (issue #301).
-- Run in Studio: require(game.ReplicatedStorage.Shared["WorldMath.spec"])()

local Config = require(script.Parent.Config)
local WorldMath = require(script.Parent.WorldMath)

return function()
	assert(WorldMath.Style(true) == "holiday", "Christmas uses holiday dressing")
	assert(WorldMath.Style(false) == "all-year", "off-season uses year-round dressing")
	local list = Config.Worlds.List
	assert(#list == 5, "expected four gated worlds plus Spawn")
	assert(
		list[1].Id == "Spawn" and list[1].Price == 0 and list[1].CoinMultiplier == 1,
		"Spawn defaults"
	)
	assert(list[2].Id == "SkyIslands" and list[2].Price > 0, "Sky Islands configured")
	assert(
		list[3].Id == "HillsideLodge" and list[3].Price >= list[2].Price * 4,
		"Hillside Lodge ~5x step"
	)
	assert(
		list[1].CoinMultiplier < list[2].CoinMultiplier
			and list[2].CoinMultiplier < list[3].CoinMultiplier
			and list[3].CoinMultiplier < list[4].CoinMultiplier
			and list[4].CoinMultiplier < list[5].CoinMultiplier,
		"multipliers strictly increase"
	)

	-- SanitizeUnlocked clamps missing, malformed and out-of-range values safely.
	assert(WorldMath.SanitizeUnlocked(nil) == 1, "nil -> 1")
	assert(WorldMath.SanitizeUnlocked(0) == 1 and WorldMath.SanitizeUnlocked(-3) == 1, "low -> 1")
	assert(
		WorldMath.SanitizeUnlocked(0 / 0) == 1 and WorldMath.SanitizeUnlocked(math.huge) == 1,
		"NaN/inf -> 1"
	)
	assert(WorldMath.SanitizeUnlocked(2.9) == 2 and WorldMath.SanitizeUnlocked(99) == 5, "clamped")

	-- Strict unlock order and price validation.
	local ok, reason, extra = WorldMath.CanUnlock(1, "HillsideLodge", 999999)
	assert(not ok and reason == "order", "cannot skip Sky Islands")

	ok, reason = WorldMath.CanUnlock(1, "Spawn", 999999)
	assert(not ok and reason == "unlocked", "cannot re-buy Spawn")

	ok, reason, extra = WorldMath.CanUnlock(1, "SkyIslands", list[2].Price - 1)
	assert(not ok and reason == "coins" and extra == 1, "short by 1 coin rejected")

	ok, reason, extra = WorldMath.CanUnlock(1, "SkyIslands", list[2].Price)
	assert(ok and reason == "ok" and extra == 2, "exact price unlocks Sky Islands")

	ok, reason = WorldMath.CanUnlock(2, "SkyIslands", 999999)
	assert(not ok and reason == "unlocked", "cannot re-buy Sky Islands")

	ok, reason, extra = WorldMath.CanUnlock(2, "HillsideLodge", list[3].Price - 50)
	assert(not ok and reason == "coins" and extra == 50, "Hillside Lodge need 50 more")

	ok, reason, extra = WorldMath.CanUnlock(2, "HillsideLodge", list[3].Price)
	assert(ok and reason == "ok" and extra == 3, "exact price unlocks Hillside Lodge")

	local candy = list[4]
	assert(candy.Id == "CandyCliffs" and candy.Price == 20000, "Candy Cliffs costs 20,000")
	ok, reason = WorldMath.CanUnlock(2, candy.Id, candy.Price)
	assert(not ok and reason == "order", "Candy Cliffs requires Hillside Lodge")
	ok, reason, extra = WorldMath.CanUnlock(3, candy.Id, candy.Price - 1)
	assert(not ok and reason == "coins" and extra == 1, "Candy Cliffs needs one more coin")
	ok, reason, extra = WorldMath.CanUnlock(3, candy.Id, candy.Price)
	assert(ok and reason == "ok" and extra == 4, "exact price unlocks Candy Cliffs")

	local lagoon = list[5]
	assert(
		lagoon.Id == "BubbleLagoon"
			and lagoon.Price == 75000
			and lagoon.CoinMultiplier == 4.5
			and lagoon.CoinMultiplier < Config.Bonuses.CoinsCap,
		"Bubble Lagoon configured under CoinsCap"
	)
	ok, reason = WorldMath.CanUnlock(3, lagoon.Id, lagoon.Price)
	assert(not ok and reason == "order", "Bubble Lagoon requires Candy Cliffs")
	ok, reason, extra = WorldMath.CanUnlock(4, lagoon.Id, lagoon.Price - 1)
	assert(not ok and reason == "coins" and extra == 1, "Bubble Lagoon needs one more coin")
	ok, reason, extra = WorldMath.CanUnlock(4, lagoon.Id, lagoon.Price)
	assert(ok and reason == "ok" and extra == 5, "exact price unlocks Bubble Lagoon")

	ok, reason = WorldMath.CanUnlock(1, "Nope", 999999)
	assert(not ok and reason == "unknown", "unknown world rejected")
	assert(WorldMath.NeedMore(list[2].Price, 0 / 0) == list[2].Price, "NaN cash treated as 0")

	-- Multipliers and NextWorld progression.
	assert(WorldMath.CoinMultiplier(1) == 1, "Spawn 1x")
	assert(WorldMath.CoinMultiplier(2) == 1.5, "Sky Islands 1.5x")
	assert(WorldMath.CoinMultiplier(3) == 2.25, "Hillside Lodge 2.25x")
	assert(WorldMath.CoinMultiplier(4) == 3.4, "Candy Cliffs 3.4x")
	assert(WorldMath.CoinMultiplier(5) == 4.5, "Bubble Lagoon 4.5x")
	local idx2, w2 = WorldMath.NextWorld(1)
	local idx3, w3 = WorldMath.NextWorld(2)
	local idx4, w4 = WorldMath.NextWorld(3)
	local idx5, w5 = WorldMath.NextWorld(4)
	local idxEnd, wEnd = WorldMath.NextWorld(5)
	assert(idx2 == 2 and w2 and w2.Id == "SkyIslands", "next from 1 is Sky Islands")
	assert(idx3 == 3 and w3 and w3.Id == "HillsideLodge", "next from 2 is Hillside Lodge")
	assert(idx4 == 4 and w4 and w4.Id == "CandyCliffs", "next from 3 is Candy Cliffs")
	assert(idx5 == 5 and w5 and w5.Id == "BubbleLagoon", "next from 4 is Bubble Lagoon")
	assert(idxEnd == nil and wEnd == nil, "no next world past Bubble Lagoon")

	-- Travel panel (issue #333): owned worlds only, known ids only, one trip per cooldown.
	local cooldown = Config.Worlds.TravelCooldownSeconds
	ok, reason, extra = WorldMath.CanTravel(1, "Spawn", math.huge, cooldown)
	assert(ok and reason == "ok" and extra == 1, "Spawn is always owned")
	ok, reason, extra = WorldMath.CanTravel(3, "SkyIslands", cooldown, cooldown)
	assert(ok and extra == 2, "owned earlier world, cooldown just over")
	ok, reason = WorldMath.CanTravel(2, "HillsideLodge", math.huge, cooldown)
	assert(not ok and reason == "locked", "unowned world rejected")
	ok, reason = WorldMath.CanTravel(99, "Nowhere", math.huge, cooldown)
	assert(not ok and reason == "unknown", "unknown id rejected")
	ok, reason = WorldMath.CanTravel(4, 42, math.huge, cooldown)
	assert(not ok and reason == "unknown", "non-string id rejected")
	ok, reason = WorldMath.CanTravel(4, "CandyCliffs", cooldown - 0.1, cooldown)
	assert(not ok and reason == "cooldown", "too soon after the last trip")
	ok, reason = WorldMath.CanTravel(4, "CandyCliffs", 0 / 0, cooldown)
	assert(not ok and reason == "cooldown", "NaN elapsed time rejected")
	for index = 2, WorldMath.Count() do
		local id = (WorldMath.ByIndex(index) :: WorldMath.WorldEntry).Id
		local gate = assert(WorldMath.GateCFrame(id), id .. " has a gate to travel to")
		local landing = gate * CFrame.new(0, 0, Config.Worlds.TravelInsideStuds)
		assert(WorldMath.ZoneIndexAt(landing.Position) == index, id .. " travel lands in its zone")
	end

	-- Zone checks and gate clearances (standing at each gate is outside its locked zone).
	assert(WorldMath.ZoneIndexAt(Vector3.zero) == 1, "plaza is Spawn")
	assert(WorldMath.ZoneIndexAt(Config.Season.Islands.Deck.Center) == 2, "deck is Sky Islands")
	assert(WorldMath.ZoneIndexAt(Config.Season.Lodge.Center) == 3, "lodge is Hillside Lodge")
	local summit = assert(WorldMath.Destination(candy.Id))
	assert(WorldMath.ZoneIndexAt(summit) == 4, "Candy Cliffs summit is gated")
	local candyGate = assert(WorldMath.GateCFrame(candy.Id))
	assert(
		WorldMath.ZoneIndexAt((candyGate * CFrame.new(0, 0, 4)).Position) == 4,
		"stairs are gated"
	)
	local lagoonDeck = assert(WorldMath.Destination(lagoon.Id))
	assert(WorldMath.ZoneIndexAt(lagoonDeck) == 5, "Bubble Lagoon deck is gated")
	local lagoonGate = assert(WorldMath.GateCFrame(lagoon.Id))
	assert(
		WorldMath.ZoneIndexAt((lagoonGate * CFrame.new(0, 0, 4)).Position) == 5,
		"Bubble Lagoon boardwalk is gated"
	)
	for _, id in { "SkyIslands", "HillsideLodge", "CandyCliffs", "BubbleLagoon" } do
		local gate = WorldMath.GateCFrame(id)
		assert(gate ~= nil, id .. " has gate CFrame")
		assert(WorldMath.ZoneIndexAt(gate.Position) == 1, id .. " gate sits outside locked zone")
	end

	print("WorldMath.spec: passed")
end
