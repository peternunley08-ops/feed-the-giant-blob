--!strict
--[[
Tests for MutationMath.Roll. No test runner is installed, so run this from the Studio
command bar:

	require(game.ReplicatedStorage.Shared["MutationMath.spec"])()

It prints "MutationMath.spec: N passed" or errors on the first failure. Nothing requires it
in game code. The odds come from Config.Mutations (None is allowed on a normal roll, and
excluded when the Day 7 flag or the Lucky Meter forces a mutation).
]]

local Config = require(script.Parent.Config)
local MutationMath = require(script.Parent.MutationMath)

local function check(condition: boolean, label: string)
	if not condition then
		error(label, 2)
	end
end

local function isRealMutation(id: string): boolean
	return MutationMath.IsValid(id) and id ~= "None"
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "day 7 force excludes None, a normal roll still can",
		run = function()
			local sawPlainNone = false
			for seed = 1, 40 do
				local forced = MutationMath.Roll(Random.new(seed), 0, true)
				check(isRealMutation(forced), "forced roll " .. seed .. " was " .. forced)
				if MutationMath.Roll(Random.new(seed), 0, false) == "None" then
					sawPlainNone = true
				end
			end
			check(sawPlainNone, "an ordinary roll should still be able to land on None")
		end,
	},
	{
		name = "lucky meter pity also excludes None",
		run = function()
			for seed = 1, 20 do
				local pity = MutationMath.Roll(Random.new(seed), Config.LuckyMeterPops, false)
				check(isRealMutation(pity), "pity roll " .. seed .. " was " .. pity)
			end
		end,
	},
	{
		name = "a forced roll then a normal roll",
		run = function()
			local rng = Random.new(1)
			local first = MutationMath.Roll(rng, 0, true)
			check(isRealMutation(first), "the forced roll is a mutation")
			local second = MutationMath.Roll(rng, 0, false)
			check(MutationMath.IsValid(second), "the next roll is still a real id")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("MutationMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("MutationMath.spec: %d passed"):format(#CASES))
end
