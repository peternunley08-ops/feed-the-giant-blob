--!strict
--[[
Tests for VillageHomesLayout. Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["VillageHomesLayout.spec"])()
]]

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.VillageHomesLayout)
local Village = require(script.Parent.ChristmasVillageLayout)

local function fail(msg: string)
	error("VillageHomesLayout.spec: " .. msg, 2)
end

local function run()
	local slots = Layout.slots()
	local scenes = Config.Season.Scenes
	local taken = {
		{ Config.Season.Village.Center, Config.Season.Village.Radius },
		{ scenes.Lake.Center, scenes.Lake.SkipRadius },
		{ scenes.Market.Center, scenes.Market.SkipRadius },
	}
	if #slots ~= 2 * #scenes.Homes.GapAngles then
		fail("expected a shop and a home per gap, got " .. #slots)
	end
	for i, slot in slots do
		for _, p in Layout.corners(slot) do
			if not Village.isInsideMap(p) then
				fail(slot.kind .. " " .. i .. " pokes off the map")
			end
			if Village.isNearPlotLane(p) then
				fail(slot.kind .. " " .. i .. " blocks a plot lane")
			end
			for _, zone in taken do
				if Vector3.new(p.X - zone[1].X, 0, p.Z - zone[1].Z).Magnitude < zone[2] then
					fail(slot.kind .. " " .. i .. " overlaps another scene")
				end
			end
		end
		for j = i + 1, #slots do
			if (slot.base.Position - slots[j].base.Position).Magnitude < Layout.WIDTH + 6 then
				fail(slot.kind .. " " .. i .. " is too close to building " .. j)
			end
		end
		if slot.base.LookVector:Dot(-slot.base.Position.Unit) < 0.99 then
			fail(slot.kind .. " " .. i .. " door does not face the plaza")
		end
	end
	for i, slot in slots do
		local function at(x: number, y: number, z: number): Vector3
			return (slot.base * CFrame.new(x, y, z)).Position
		end
		local half = Vector3.new(Layout.WIDTH / 2, 0, Layout.DEPTH / 2)
		local found = Layout.inside(at(0, 5, 0))
		if not found or found.kind ~= slot.kind or found.base ~= slot.base then
			fail(slot.kind .. " " .. i .. " room center is not inside")
		end
		if Layout.inside(at(0, Layout.FLOOR - 0.5, 0)) then
			fail(slot.kind .. " " .. i .. " counts a spot below the floor as inside")
		end
		if Layout.inside(at(half.X + 0.5, 5, 0)) then
			fail(slot.kind .. " " .. i .. " counts a spot just outside the side wall")
		end
		if Layout.inside(at(0, 3, -half.Z - 1.5)) then
			fail(slot.kind .. " " .. i .. " counts the doorstep as inside")
		end
		if Layout.inside(at(0, Layout.HEIGHT + 3, 0)) then
			fail(slot.kind .. " " .. i .. " counts the air above the roof")
		end
	end
	-- A ground-snap lift moves the room with the building.
	local first = slots[1].base
	Layout.setLift(1, 10)
	local lifted = Layout.inside((first * CFrame.new(0, 15, 0)).Position)
	local old = Layout.inside((first * CFrame.new(0, 5, 0)).Position)
	Layout.setLift(1, 0)
	if not lifted or lifted.base ~= first then
		fail("a lifted room center is not inside")
	end
	if old then
		fail("the unlifted room spot still counts after a lift")
	end
	-- Seats: two stools per table, plus the home sofa resting on top of its base.
	local expected = { Coffee = 8, Bakery = 4, Sweets = 4, Books = 2, Toys = 0, Home = 3 }
	for kind, count in expected do
		if #Layout.seatSpots(kind) ~= count then
			fail(kind .. " should have " .. count .. " seats")
		end
	end
	local sofa = Layout.seatSpots("Home")[3]
	local sofaTop = Layout.FLOOR + Layout.SOFA_HEIGHT
	if math.abs(sofa.cf.Position.Y - sofa.size.Y / 2 - sofaTop) > 1e-3 then
		fail("the sofa seat is not resting on the sofa base")
	end
	if sofa.cf.LookVector.Z < 0.99 then
		fail("the sofa seat does not face the fireplace")
	end
	print("VillageHomesLayout.spec: " .. #slots .. " buildings OK")
end

return run
