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

	for _, slot in slots do
		if not Layout.isInsideMap(slot.position) then
			fail("cottage outside map at " .. tostring(slot.position))
		end
		if Layout.isNearPlotLane(slot.position) then
			fail("cottage on a plot lane at " .. tostring(slot.position))
		end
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
