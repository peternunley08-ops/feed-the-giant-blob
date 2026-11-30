--!strict
--[[
Tests for StandingFeeding. Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["StandingFeeding.spec"])()
]]

local Bonuses = require(script.Parent.Bonuses)
local StandingFeeding = require(script.Parent.StandingFeeding)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function hasSource(summary: Bonuses.Summary, name: string): boolean
	for _, item in summary.items do
		if item.name == name then
			return true
		end
	end
	return false
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "own blob attrs count; another player's blob attrs do not",
		run = function()
			local own: { Bonuses.Entry } = {}
			StandingFeeding.Append(own, {
				yumCombo = 10,
				ownBlob = { frenzyMultiplier = 1.25, buddyBonusPercent = 10 },
			})
			local ownSummary = Bonuses.Summarize(own)
			eq(hasSource(ownSummary, "Yum Combo"), true, "own combo")
			eq(hasSource(ownSummary, "Feeding Frenzy"), true, "own frenzy")
			eq(hasSource(ownSummary, "Best Buddies"), true, "own buddies")

			local stranger: { Bonuses.Entry } = {}
			StandingFeeding.Append(stranger, {
				yumCombo = 10,
				ownBlob = nil,
			})
			local strangerSummary = Bonuses.Summarize(stranger)
			eq(hasSource(strangerSummary, "Yum Combo"), true, "stranger combo still on player")
			eq(hasSource(strangerSummary, "Feeding Frenzy"), false, "no stranger frenzy")
			eq(hasSource(strangerSummary, "Best Buddies"), false, "no stranger buddies")
		end,
	},
	{
		name = "reset server values drop all three feeding boosts from the summary",
		run = function()
			local entries: { Bonuses.Entry } = {}
			StandingFeeding.Append(entries, {
				yumCombo = 0,
				ownBlob = { frenzyMultiplier = 1, buddyBonusPercent = 0 },
			})
			local summary = Bonuses.Summarize(entries)
			eq(#summary.items, 0, "no summary items")
			eq(summary.growth, 1, "growth neutral")
			eq(summary.coins, 1, "coins neutral")
		end,
	},
	{
		name = "plot blob pick uses owner blob, not a stranger's active boosts",
		run = function()
			local userId = 42
			local foreignAttrs = { frenzyMultiplier = 1.25, buddyBonusPercent = 30 }
			local ownAttrs = { frenzyMultiplier = 1, buddyBonusPercent = 0 }
			local picked = StandingFeeding.SelectOwnedBlob({
				{ ownerUserId = 99, blob = foreignAttrs },
				{ ownerUserId = userId, blob = ownAttrs },
			}, userId)
			eq(picked, ownAttrs, "selected own plot blob")

			local entries: { Bonuses.Entry } = {}
			StandingFeeding.Append(entries, {
				yumCombo = 0,
				ownBlob = picked,
			})
			local summary = Bonuses.Summarize(entries)
			eq(hasSource(summary, "Feeding Frenzy"), false, "no foreign frenzy on chip")
			eq(hasSource(summary, "Best Buddies"), false, "no foreign buddies on chip")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("StandingFeeding.spec '%s' failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("StandingFeeding.spec: %d passed"):format(#CASES))
end
