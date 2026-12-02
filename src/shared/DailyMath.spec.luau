--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["DailyMath.spec"])()

local BabyMath = require(script.Parent.BabyMath)
local Config = require(script.Parent.Config)
local DailyMath = require(script.Parent.DailyMath)

return function(): number
	local goalDays = Config.DailyGoal.Days
	assert(goalDays == 28, "Daily goal should be 28 days")

	-- Old profiles load cleanly: brand new -> 0, returning with streak -> seeded from streak.
	assert(DailyMath.SanitizeLoginCount(nil, 0) == 0, "New save starts at 0 logins")
	assert(DailyMath.SanitizeLoginCount(nil, 5) == 5, "Old save seeds from existing DailyStreak")
	assert(DailyMath.SanitizeLoginCount(12, 2) == 12, "Saved login count is preserved")
	assert(DailyMath.SanitizeLoginCount(-3, 0) == 0, "Negative count clamps to 0")

	-- Progress and remaining calculation clamp cleanly at the 28-day cap.
	local n0, g0, r0 = DailyMath.GoalProgress(0)
	assert(n0 == 0 and g0 == 28 and r0 == 28, "0 logins -> 0/28, 28 remaining")
	local n27, _, r27 = DailyMath.GoalProgress(27)
	assert(n27 == 27 and r27 == 1, "27 logins -> 27/28, 1 remaining")
	local n40, _, r40 = DailyMath.GoalProgress(40)
	assert(n40 == 28 and r40 == 0, "Over 28 clamps to 28/28, 0 remaining")

	-- One-time grant guard: never grants early and never grants twice.
	assert(not DailyMath.ShouldGrantGoal(27, false), "Does not grant at 27")
	assert(DailyMath.ShouldGrantGoal(28, false), "Grants at 28 when unclaimed")
	assert(not DailyMath.ShouldGrantGoal(28, true), "Never grants twice at 28")
	assert(not DailyMath.ShouldGrantGoal(35, true), "Never grants twice after 28")

	-- Prompt text handles plural, singular, and unlocked states.
	assert(
		DailyMath.GoalPromptText(0, false, Config.DailyGoal.BabyId)
			== "28 more daily logins and it's yours!",
		"Plural remaining text"
	)
	assert(
		DailyMath.GoalPromptText(27, false, Config.DailyGoal.BabyId)
			== "1 more daily login and it's yours!",
		"Singular remaining text"
	)
	assert(
		string.find(DailyMath.GoalPromptText(28, true, Config.DailyGoal.BabyId), "Unlocked!") ~= nil,
		"Unlocked text"
	)

	-- Exclusive baby resolves to Legendary rarity and is never in the normal egg pool.
	local rarity = BabyMath.FindBaby(Config.DailyGoal.BabyId)
	assert(
		rarity ~= nil and rarity.Id == Config.DailyGoal.Rarity,
		"Exclusive baby has valid rarity"
	)
	for _, entry in Config.BabyRarities do
		assert(
			table.find(entry.Babies, Config.DailyGoal.BabyId) == nil,
			"Exclusive baby must not be rollable from eggs"
		)
	end

	print("DailyMath.spec: 5 passed")
	return 5
end
