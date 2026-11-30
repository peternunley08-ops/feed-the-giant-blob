--!strict
--[[
Tests for ChristmasVillageLayout (issue #130). Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["ChristmasVillageLayout.spec"])()
]]

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.ChristmasVillageLayout)

local function fail(msg: string)
	error("ChristmasVillageLayout.spec: " .. msg, 2)
end

local function run()
	local village = Config.Season.Village
	local slots = Layout.cottageSlots(village.Center)
	if #slots ~= 6 then
		fail("expected 6 cottage slots, got " .. #slots)
	end

	local margin = village.SkipMargin or 8
	local exclusion = Layout.gridExclusionRadius(village.Radius, margin)

	local maxScale = Layout.COTTAGE_MAX_SCALE
	for _, slot in slots do
		if not Layout.cottageFacesTree(slot.position, slot.yaw, village.Center) then
			fail("cottage front must face the tree at " .. tostring(slot.position))
		end
		if not Layout.cottageInsideMap(slot.position, slot.yaw, maxScale) then
			fail("cottage footprint outside map at " .. tostring(slot.position))
		end
		if Layout.isNearPlotLane(slot.position) then
			fail("cottage center on a plot lane at " .. tostring(slot.position))
		end
		if Layout.cottageNearPlotLaneWithFootprint(slot.position, slot.yaw, maxScale) then
			fail("cottage footprint on a plot lane at " .. tostring(slot.position))
		end
		for _, pad in
			{
				Vector3.new(140, 0, 0),
				Vector3.new(99, 0, 99),
				Vector3.new(0, 0, 140),
				Vector3.new(-99, 0, 99),
				Vector3.new(-140, 0, 0),
				Vector3.new(-99, 0, -99),
				Vector3.new(0, 0, -140),
				Vector3.new(99, 0, -99),
			}
		do
			if Layout.cottageOverlapsPlotPad(slot.position, slot.yaw, maxScale, pad) then
				fail("cottage footprint overlaps plot pad at " .. tostring(slot.position))
			end
		end
		for _, spawn in
			{
				Vector3.new(188, 0, 0),
				Vector3.new(133, 0, 133),
				Vector3.new(0, 0, 188),
				Vector3.new(-133, 0, 133),
				Vector3.new(-188, 0, 0),
				Vector3.new(-133, 0, -133),
				Vector3.new(0, 0, -188),
				Vector3.new(133, 0, -133),
			}
		do
			if Layout.cottageOverlapsSpawnPad(slot.position, slot.yaw, maxScale, spawn) then
				fail("cottage footprint overlaps spawn pad at " .. tostring(slot.position))
			end
		end
	end

	-- Center-only clearance passes; max-scale footprint must still catch this pad clip.
	local examplePos = Vector3.new(119, 0, 22.5)
	if Layout.isNearPlotLane(examplePos) then
		fail("example cottage center should not trip the center-only lane test")
	end
	if not Layout.cottageOverlapsPlotPad(examplePos, 0, maxScale, Vector3.new(140, 0, 0)) then
		fail("footprint spec should catch pad clip at (119, 0, 22.5)")
	end

	local laneClipPos = Vector3.new(105.58, 0, 0)
	if not Layout.cottageNearPlotLaneWithFootprint(laneClipPos, 0, maxScale) then
		fail("footprint spec should catch lane edge clip at (105.58, 0, 0)")
	end
	-- Off-centre encroachment that point sampling missed (footprint 29.96 studs from the lane end).
	if not Layout.cottageNearPlotLaneWithFootprint(Vector3.new(104.05, 0, -1.84), 0, maxScale) then
		fail("footprint spec should catch off-centre lane clip at (104.05, 0, -1.84)")
	end

	if not Layout.cellInVillage(village.Center, village.Center, exclusion) then
		fail("village center should sit inside the exclusion disc")
	end
	if not Layout.cellInVillage(village.Center, village.Center, village.Radius) then
		fail("center should be inside village radius")
	end

	local pad1 = Vector3.new(140, 0, 0)
	if Layout.cellInVillage(pad1, village.Center, exclusion) then
		fail("Plot1 pad must stay outside the village exclusion zone")
	end

	print("ChristmasVillageLayout.spec: " .. #slots .. " cottage slots OK")
end

return run
