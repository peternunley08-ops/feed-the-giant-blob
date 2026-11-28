--!strict
-- Every tunable number lives here. Change values here, not in game code.

local Config = {
	StartingCash = 0,
	CashPerTick = 1,
	TickSeconds = 1,

	LeaderboardWriteSeconds = 60,
	LeaderboardRefreshSeconds = 120,
	LeaderboardPollSeconds = 1,
	LeaderboardRetryAttempts = 3,
	LeaderboardRetrySeconds = 1,
	LeaderboardBudgetReserve = 1,
	LeaderboardShutdownSeconds = 25,
}

return table.freeze(Config)
