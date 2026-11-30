--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["BadgesMath.spec"])()
]]

local BadgesMath = require(script.Parent.BadgesMath)

local TEST_BADGES: BadgesMath.BadgeTable = {
	FirstPop = 0,
	Pop100 = 12345,
	Bad = -1,
}

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "badge id lookup and zero skip",
		run = function()
			eq(BadgesMath.BadgeId(TEST_BADGES, "FirstPop"), 0, "zero id")
			eq(BadgesMath.BadgeId(TEST_BADGES, "Pop100"), 12345, "real id")
			eq(BadgesMath.BadgeId(TEST_BADGES, "Nope"), 0, "missing key")
			eq(BadgesMath.BadgeId({ Bad = nil :: any }, "Bad"), 0, "nil value")
			eq(BadgesMath.BadgeId(TEST_BADGES, "Bad"), 0, "negative")
			eq(BadgesMath.ShouldAward(0), false, "zero skips")
			eq(BadgesMath.ShouldAward(1), true, "positive awards")
		end,
	},
	{
		name = "save milestones",
		run = function()
			local tiers = { "Green", "Blue", "Pink" }
			eq(
				BadgesMath.AllTiersUnlocked({ Green = true, Blue = true, Pink = true }, tiers),
				true,
				"all tiers"
			)
			eq(BadgesMath.AllTiersUnlocked({ Green = true }, tiers), false, "missing tier")
			eq(BadgesMath.AnyDexRowClaimed({ Jelly = true }), true, "row claimed")
			eq(BadgesMath.AnyDexRowClaimed({}), false, "no rows")
			eq(BadgesMath.StreakDay7(7, 7), true, "day 7")
			eq(BadgesMath.StreakDay7(6, 7), false, "day 6")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("BadgesMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("BadgesMath.spec: %d passed"):format(#CASES))
end
