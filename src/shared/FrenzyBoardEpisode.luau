--!strict

export type Tokens = { [number]: number }

local Episode = {}

function Episode.bumpWinnerClearToken(tokens: Tokens, ownerId: number): number
	local token = (tokens[ownerId] or 0) + 1
	tokens[ownerId] = token
	return token
end

function Episode.beginWinnerHold(tokens: Tokens, ownerId: number): number
	return Episode.bumpWinnerClearToken(tokens, ownerId)
end

function Episode.shouldClearWinnerBoard(
	tokens: Tokens,
	ownerId: number,
	scheduledToken: number
): boolean
	return tokens[ownerId] == scheduledToken
end

function Episode.onOwnerRemoved(tokens: Tokens, ownerId: number)
	tokens[ownerId] = nil
end

export type FrenzyCountResult = {
	wasActive: boolean,
	nowActive: boolean,
	cancelPendingWinnerClear: boolean,
	beginWinnerHold: boolean,
	clearParticipantBoards: boolean,
	resetLiveFeed: boolean,
}

function Episode.onFrenzyCount(
	wasActive: boolean,
	count: number,
	minActive: number
): FrenzyCountResult
	local nowActive = count >= minActive
	return {
		wasActive = wasActive,
		nowActive = nowActive,
		cancelPendingWinnerClear = nowActive and not wasActive,
		beginWinnerHold = not nowActive and wasActive,
		clearParticipantBoards = nowActive and not wasActive,
		resetLiveFeed = nowActive and not wasActive,
	}
end

return table.freeze(Episode)
