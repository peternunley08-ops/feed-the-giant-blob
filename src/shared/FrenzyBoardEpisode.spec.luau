--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["FrenzyBoardEpisode.spec"])()

local Episode = require(script.Parent.FrenzyBoardEpisode)

return function()
	local tokens: Episode.Tokens = {}
	local owner = 101

	local start = Episode.onFrenzyCount(false, 2, 2)
	assert(start.nowActive and start.resetLiveFeed and not start.beginWinnerHold, "frenzy start")

	local live = Episode.onFrenzyCount(true, 5, 2)
	assert(live.nowActive and not live.beginWinnerHold and not live.resetLiveFeed, "stay live")

	local ended = Episode.onFrenzyCount(true, 0, 2)
	assert(ended.beginWinnerHold and not ended.nowActive, "frenzy end")
	local holdToken = Episode.beginWinnerHold(tokens, owner)
	assert(holdToken == 1 and tokens[owner] == 1, "winner hold token")

	local scheduled = holdToken
	assert(Episode.shouldClearWinnerBoard(tokens, owner, scheduled), "clear within window")

	local restart = Episode.onFrenzyCount(false, 3, 2)
	assert(
		restart.cancelPendingWinnerClear and restart.clearParticipantBoards,
		"restart within winner window"
	)
	Episode.bumpWinnerClearToken(tokens, owner)
	assert(tokens[owner] == 2, "restart bumps token")
	assert(
		not Episode.shouldClearWinnerBoard(tokens, owner, scheduled),
		"stale winner timer ignored"
	)

	local ownerTwo = 202
	local tokenTwo = Episode.beginWinnerHold(tokens, ownerTwo)
	Episode.onOwnerRemoved(tokens, ownerTwo)
	assert(tokens[ownerTwo] == nil, "owner leave drops token")
	assert(
		not Episode.shouldClearWinnerBoard(tokens, ownerTwo, tokenTwo),
		"removed owner never clears"
	)
end
