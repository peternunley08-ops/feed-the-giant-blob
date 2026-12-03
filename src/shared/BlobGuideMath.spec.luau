--!strict
-- Self-check for Blob Guide world cards, key places and wayfinder math (issue #297).
-- Run in Studio: require(game.ReplicatedStorage.Shared["BlobGuideMath.spec"])()

local BlobGuideMath = require(script.Parent.BlobGuideMath)
local Config = require(script.Parent.Config)
local WorldMath = require(script.Parent.WorldMath)

return function()
	-- World cards progression for Spawn-only player with 450 coins (halfway to Sky Islands).
	local c1 = BlobGuideMath.WorldCards(1, 450, true)
	assert(#c1 == 5, "five worlds shown in holiday map")
	assert(c1[1].status == "unlocked" and c1[1].canGuide, "Spawn unlocked")
	assert(c1[2].status == "saving" and c1[2].needMore == 450 and c1[2].canGuide, "Sky saving")
	assert(math.abs(c1[2].progress - 0.5) < 0.001, "halfway progress")
	assert(c1[3].status == "locked" and not c1[3].canGuide, "Hillside locked behind Sky")

	-- Exact coins mark next world as ready.
	local cReady = BlobGuideMath.WorldCards(1, 900, true)
	assert(
		cReady[2].status == "ready" and cReady[2].needMore == 0 and cReady[2].progress == 1,
		"exact coins mark Sky Islands ready"
	)

	-- Unlocked Sky Islands opens Hillside Lodge as next.
	local c2 = BlobGuideMath.WorldCards(2, 4500, true)
	assert(
		c2[2].status == "unlocked" and c2[3].status == "ready" and c2[3].canGuide,
		"unlocked Sky opens Hillside Lodge"
	)

	-- Seasonal dressing leaves world progress and the route to the next gate available.
	local offSeason = BlobGuideMath.WorldCards(2, 4500, false)
	assert(#offSeason == #c2, "both seasons show all worlds")
	assert(
		offSeason[2].status == "unlocked" and offSeason[3].status == "ready",
		"off-season progress"
	)
	local areas = #Config.HomeAreas.List
	assert(#BlobGuideMath.KeyPlaces(false) == 2 + areas, "off-season: My Blob, Plaza, home areas")
	assert(#BlobGuideMath.KeyPlaces(true) == 5 + areas, "holiday: 5 key places + home areas")
	local first = Config.HomeAreas.List[1]
	local areaPos, areaLabel = BlobGuideMath.TargetPosition(first.Id, 1, nil)
	assert(areaPos and areaLabel == first.Name, "home areas are guide targets")

	for _, christmas in { true, false } do
		local locked = BlobGuideMath.WorldCards(2, 20000, christmas)[4]
		local saving = BlobGuideMath.WorldCards(3, 19999, christmas)[4]
		local ready = BlobGuideMath.WorldCards(3, 20000, christmas)[4]
		local open = BlobGuideMath.WorldCards(4, 0, christmas)[4]
		assert(locked.status == "locked" and not locked.canGuide, "Candy Cliffs requires the lodge")
		assert(
			saving.status == "saving" and saving.needMore == 1,
			"Candy Cliffs needs one more coin"
		)
		assert(ready.status == "ready" and ready.canGuide, "Candy Cliffs gate is available")
		assert(open.status == "unlocked" and open.canGuide, "Candy Cliffs summit is available")
	end

	local candyGate = assert(WorldMath.GateCFrame("CandyCliffs"))
	local candyGatePos, candyGateLabel = BlobGuideMath.TargetPosition("CandyCliffs", 3, nil)
	assert(
		candyGatePos == candyGate.Position and candyGateLabel == "Candy Cliffs Gate",
		"candy gate"
	)
	local candyPos = BlobGuideMath.TargetPosition("CandyCliffs", 4, nil)
	assert(candyPos == WorldMath.Destination("CandyCliffs"), "candy summit")

	for _, christmas in { true, false } do
		local locked = BlobGuideMath.WorldCards(3, 75000, christmas)[5]
		local saving = BlobGuideMath.WorldCards(4, 74999, christmas)[5]
		local ready = BlobGuideMath.WorldCards(4, 75000, christmas)[5]
		local open = BlobGuideMath.WorldCards(5, 0, christmas)[5]
		assert(
			locked.status == "locked" and not locked.canGuide,
			"Bubble Lagoon requires Candy Cliffs"
		)
		assert(
			saving.status == "saving" and saving.needMore == 1,
			"Bubble Lagoon needs one more coin"
		)
		assert(ready.status == "ready" and ready.canGuide, "Bubble Lagoon gate is available")
		assert(open.status == "unlocked" and open.canGuide, "Bubble Lagoon deck is available")
	end

	local lagoonGate = assert(WorldMath.GateCFrame("BubbleLagoon"))
	local lagoonGatePos, lagoonGateLabel = BlobGuideMath.TargetPosition("BubbleLagoon", 4, nil)
	assert(
		lagoonGatePos == lagoonGate.Position and lagoonGateLabel == "Bubble Lagoon Gate",
		"bubble lagoon gate"
	)
	local lagoonPos, lagoonLabel = BlobGuideMath.TargetPosition("BubbleLagoon", 5, nil)
	assert(
		lagoonPos == WorldMath.Destination("BubbleLagoon") and lagoonLabel == "Bubble Lagoon",
		"bubble lagoon deck"
	)

	-- Target positions point to gates while locked and interiors once unlocked.
	local skyGate = assert(WorldMath.GateCFrame("SkyIslands"))
	local lockedPos, lockedLabel = BlobGuideMath.TargetPosition("SkyIslands", 1, nil)
	assert(lockedPos == skyGate.Position and lockedLabel == "Sky Islands Gate", "locked -> gate")
	local openPos, openLabel = BlobGuideMath.TargetPosition("SkyIslands", 2, nil)
	assert(
		openPos == Config.Season.Islands.Deck.Center and openLabel == "Sky Islands",
		"open -> deck"
	)

	local plotPos = Vector3.new(40, 0, -25)
	local blobPos = BlobGuideMath.TargetPosition("MyBlob", 1, plotPos)
	assert(blobPos == plotPos, "MyBlob uses own plot position")
	assert(BlobGuideMath.TargetPosition("MyBlob", 1, nil) == nil, "no plot yet returns nil")
	assert(BlobGuideMath.TargetPosition("UnknownPlace", 1, nil) == nil, "unknown returns nil")

	-- Arrival checks use horizontal distance and guard negative/NaN radius.
	assert(
		BlobGuideMath.HasArrived(Vector3.new(10, 50, 0), Vector3.new(0, 0, 0), 14),
		"within radius"
	)
	assert(not BlobGuideMath.HasArrived(Vector3.new(20, 0, 0), Vector3.zero, 14), "outside radius")
	assert(not BlobGuideMath.HasArrived(Vector3.zero, Vector3.zero, -1), "negative radius false")

	-- Goal arrow (issue #335): tutorial, then an affordable gate, then feed/pop tasks at home.
	local sky = assert(WorldMath.ByIndex(2))
	assert(BlobGuideMath.GoalId(false, 1, 1e9, nil) == "MyBlob", "tutorial points home")
	assert(BlobGuideMath.GoalId(true, 1, sky.Price, "feed") == sky.Id, "affordable gate wins")
	assert(BlobGuideMath.GoalId(true, 1, sky.Price - 1, "pop") == "MyBlob", "pop task -> home")
	assert(BlobGuideMath.GoalId(true, 1, 0 / 0, "visit") == nil, "visit task, NaN cash: none")
	assert(BlobGuideMath.GoalId(true, WorldMath.Count(), 1e9, nil) == nil, "all worlds open: none")

	print("BlobGuideMath.spec: passed")
end
