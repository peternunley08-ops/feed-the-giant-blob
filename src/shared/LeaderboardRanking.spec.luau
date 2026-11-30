--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["LeaderboardRanking.spec"])()

local Ranking = require(script.Parent.LeaderboardRanking)

return function()
	local rows = Ranking.Rows({
		{ key = "42", value = 20 },
		{ key = "bad", value = 19 },
		{ key = "12", value = 18 },
		{ key = "23", value = 18 },
	})
	assert(
		#rows == 3 and rows[1].userId == 42 and rows[1].score == 20,
		"Drop malformed keys and keep the first score"
	)
	assert(rows[2].userId == 12 and rows[3].userId == 23, "Keep the datastore's order for ties")
	assert(Ranking.Format("Pops", 0) == "0", "Show zero without grouping")
	assert(Ranking.Format("Pops", 1234567) == "1,234,567", "Group POPs in thousands")
	assert(Ranking.Format("Size", 1234) == "12.34 studs", "Convert hundredths to studs")
end
