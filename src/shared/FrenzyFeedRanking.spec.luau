--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["FrenzyFeedRanking.spec"])()

local Ranking = require(script.Parent.FrenzyFeedRanking)

return function()
	local tied = {
		{ userId = 2, fed = 50, name = "B" },
		{ userId = 1, fed = 50, name = "A" },
		{ userId = 3, fed = 40, name = "C" },
	}
	local top = Ranking.Top(tied, 3)
	assert(#top == 3 and top[1].userId == 1 and top[2].userId == 2, "Ties break on lower user id")
	assert(top[3].userId == 3, "Third place by fed amount")

	local two = Ranking.Top({ { userId = 9, fed = 1, name = "Solo" } }, 3)
	assert(#two == 1 and two[1].userId == 9, "Fewer than three players")

	local studio = Ranking.Top({ { userId = -1, fed = 5, name = "Studio" } }, 3)
	assert(#studio == 1 and studio[1].userId == -1, "Studio negative user ids count")

	local left = Ranking.WithoutUser({
		{ userId = 1, fed = 10, name = "Stay" },
		{ userId = 2, fed = 99, name = "Gone" },
	}, 2)
	top = Ranking.Top(left, 3)
	assert(#top == 1 and top[1].userId == 1, "Player who left drops out of ranking")
end
