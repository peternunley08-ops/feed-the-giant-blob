--!strict
--[[
VillageLifeMath checks. Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["VillageLifeMath.spec"])()
]]

local VillageLifeMath = require(script.Parent.VillageLifeMath)

return function()
	local function eq(actual: any, expected: any, label: string)
		if actual ~= expected then
			error(
				("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)),
				2
			)
		end
	end

	local function near(actual: number, expected: number, label: string)
		if math.abs(actual - expected) > 1e-4 then
			error(
				("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)),
				2
			)
		end
	end

	local function check(condition: boolean, label: string)
		if not condition then
			error(label, 2)
		end
	end

	local ROUTE: VillageLifeMath.Route = {
		waypoints = {
			Vector3.new(0, 0, 0),
			Vector3.new(10, 0, 0),
			Vector3.new(10, 0, 10),
		},
		legDurations = { 4, 4, 4 },
		pauseDurations = { 0, 2, 0 },
	}

	local passed = 0
	local function case(name: string, run: () -> ())
		local ok, err = pcall(run)
		if not ok then
			error(name .. ": " .. tostring(err), 2)
		end
		passed += 1
	end

	case("routePeriod sums legs and pauses", function()
		eq(VillageLifeMath.routePeriod(ROUTE), 14, "period")
	end)

	case("routePositionAtTime at start", function()
		local pos, _, sitting = VillageLifeMath.routePositionAtTime(ROUTE, 0)
		near(pos.X, 0, "start x")
		near(pos.Z, 0, "start z")
		eq(sitting, false, "not sitting")
	end)

	case("routePositionAtTime mid leg", function()
		local pos, _, sitting = VillageLifeMath.routePositionAtTime(ROUTE, 2)
		near(pos.X, 5, "mid leg x")
		eq(sitting, false, "walking")
	end)

	case("routePositionAtTime sit pause", function()
		local pos, _, sitting = VillageLifeMath.routePositionAtTime(ROUTE, 9)
		near(pos.X, 10, "pause waypoint x")
		near(pos.Z, 10, "pause waypoint z")
		eq(sitting, true, "sitting during pause")
	end)

	case("circlePositionAtTime completes a lap", function()
		local a, _ = VillageLifeMath.circlePositionAtTime(Vector3.zero, 8, 0, 12)
		local b, _ = VillageLifeMath.circlePositionAtTime(Vector3.zero, 8, 12, 12)
		near((a - b).Magnitude, 0, "full period returns to start")
	end)

	case("twinkleWave stays in range", function()
		for i = 0, 5 do
			local v = VillageLifeMath.twinkleWave(i, 6, 3.7, 2, 6)
			check(v >= 0.45 and v <= 1, "twinkle in range")
		end
	end)

	print("VillageLifeMath.spec: " .. passed .. " passed")
end
