--!strict
--[[
Tests for VillageTreeMath (issue #134). Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["VillageTreeMath.spec"])()
]]

local VillageTreeMath = require(script.Parent.VillageTreeMath)
local Config = require(script.Parent.Config)

local function fail(msg: string)
	error("VillageTreeMath.spec: " .. msg, 2)
end

local function run()
	local tree = Config.Season.Village.Tree
	local solo = VillageTreeMath.throwTarget(1)
	local expectedSolo = math.clamp(
		math.floor(tree.TreeTarget * tree.TargetPlayerFactor(1) + 0.5),
		tree.TargetMin,
		tree.TargetMax
	)
	if solo ~= expectedSolo then
		fail(("solo target %d != %d"):format(solo, expectedSolo))
	end

	local many = VillageTreeMath.throwTarget(8)
	if many < solo then
		fail("8-player target should be at least the solo target")
	end
	if many > tree.TargetMax then
		fail("target must respect TargetMax")
	end

	local zero = VillageTreeMath.throwTarget(0)
	if zero ~= solo then
		fail("zero players should use solo scaling")
	end

	print("VillageTreeMath.spec: solo=" .. solo .. " eight=" .. many)
end

return run
