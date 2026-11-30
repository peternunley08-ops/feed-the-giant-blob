--!strict
--[[
Tests for VillageTreeMath (issue #134). Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["VillageTreeMath.spec"])()
]]

local VillageTreeMath = require(script.Parent.VillageTreeMath)

local function fail(msg: string)
	error("VillageTreeMath.spec: " .. msg, 2)
end

local function run()
	local cases = {
		{ players = 0, expected = 48 },
		{ players = 1, expected = 48 },
		{ players = 2, expected = 65 },
		{ players = 8, expected = 166 },
		{ players = 12, expected = 233 },
		{ players = 13, expected = 240 },
	}
	for _, case in cases do
		local target = VillageTreeMath.throwTarget(case.players)
		if target ~= case.expected then
			fail(("%d players: target %d != %d"):format(case.players, target, case.expected))
		end
	end

	print("VillageTreeMath.spec: all player counts passed")
end

return run
