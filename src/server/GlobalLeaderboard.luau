--!strict
-- The only game-facing adapter for OrderedDataStores; Submit accepts server-owned stats.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
assert(RunService:IsServer(), "GlobalLeaderboard must only be required on the server")
local Config = require(ReplicatedStorage.Shared.Config)
local MAX_SAFE_INTEGER = 2 ^ 53 - 1
local TOP_SIZE = 100
local WRITE_BUDGETS =
	{ Enum.DataStoreRequestType.GetAsync, Enum.DataStoreRequestType.SetIncrementSortedAsync }
local READ_BUDGETS = { Enum.DataStoreRequestType.GetSortedAsync }

export type Entry = { UserId: number, Name: string, Value: number }
type State = {
	Name: string,
	Store: OrderedDataStore?,
	Best: { [number]: number },
	Pending: { [number]: number },
	NextWrite: { [number]: number },
	Busy: { [number]: boolean },
	Top: { Entry },
	Refreshing: boolean,
	RefreshAt: number,
}
local Board = {}
Board.__index = Board
export type Leaderboard = typeof(setmetatable({} :: State, Board))
local boards: { [string]: Leaderboard } = {}
local names: { [number]: string } = {}
local memoryOnly = false
local closing = false
local deadline = math.huge

local function validValue(value: number): boolean
	return typeof(value) == "number" and value >= 0 and value <= MAX_SAFE_INTEGER and value % 1 == 0
end

local function request(
	board: Leaderboard,
	budgets: { Enum.DataStoreRequestType },
	callback: (OrderedDataStore) -> any
): (boolean, any)
	for attempt = 1, Config.LeaderboardRetryAttempts do
		if memoryOnly or os.clock() >= deadline then
			return false, nil
		end
		for _, budget in budgets do
			local ok, available = pcall(function()
				return DataStoreService:GetRequestBudgetForRequestType(budget)
			end)
			if not ok or available <= Config.LeaderboardBudgetReserve then
				return false, nil -- Leave work queued rather than entering Roblox's throttle queue.
			end
		end
		local ok, result = pcall(function()
			if not board.Store then
				board.Store = DataStoreService:GetOrderedDataStore(board.Name)
			end
			return callback(board.Store :: OrderedDataStore)
		end)
		if ok then
			return true, result
		end
		if RunService:IsStudio() then
			if not memoryOnly then
				memoryOnly = true
				warn(
					"GlobalLeaderboard: Studio storage unavailable; using in-memory boards for this session."
				)
			end
			return false, nil
		end
		if attempt < Config.LeaderboardRetryAttempts then
			task.wait(
				math.min(
					Config.LeaderboardRetrySeconds * 2 ^ (attempt - 1),
					math.max(0, deadline - os.clock())
				)
			)
		end
	end
	warn("GlobalLeaderboard: storage request failed for " .. board.Name .. "; will retry later.")
	return false, nil
end

local function flush(board: Leaderboard, userId: number, force: boolean)
	while board.Busy[userId] do
		if not force or os.clock() >= deadline then
			return
		end
		task.wait(Config.LeaderboardPollSeconds)
	end
	local value = board.Pending[userId]
	if value == nil or (not force and os.clock() < board.NextWrite[userId]) then
		return
	end
	board.Busy[userId] = true
	local ok, stored = request(board, WRITE_BUDGETS, function(store)
		return store:UpdateAsync(tostring(userId), function(old)
			return math.max(if validValue(old) then old else 0, value)
		end)
	end)
	if ok then
		board.Best[userId] = math.max(board.Best[userId], stored)
	end
	-- A larger Submit may have arrived while UpdateAsync yielded.
	if (ok or memoryOnly) and board.Pending[userId] == value then
		board.Pending[userId] = nil
	end
	board.NextWrite[userId] = os.clock() + Config.LeaderboardWriteSeconds
	board.Busy[userId] = nil
end

local function refresh(board: Leaderboard)
	if board.Refreshing then
		return
	end
	board.Refreshing = true
	local rows = {}
	local ok, page = request(board, READ_BUDGETS, function(store)
		return store:GetSortedAsync(false, TOP_SIZE):GetCurrentPage()
	end)
	if memoryOnly then
		for userId, value in board.Best do
			table.insert(rows, { key = tostring(userId), value = value })
		end
		table.sort(rows, function(a, b)
			return a.value > b.value or (a.value == b.value and tonumber(a.key) < tonumber(b.key))
		end)
	elseif ok then
		rows = page
	end
	if ok or memoryOnly then
		local top: { Entry } = {}
		for index, row in rows do
			if index > TOP_SIZE then
				break
			end
			local userId = tonumber(row.key)
			if userId and userId % 1 == 0 and validValue(row.value) then
				if not names[userId] then
					local found, name = pcall(function()
						return Players:GetNameFromUserIdAsync(userId)
					end)
					names[userId] = if found then name else "Player"
				end
				table.insert(top, { UserId = userId, Name = names[userId], Value = row.value })
			end
		end
		board.Top = top -- Publish only the complete snapshot; GetTop never waits on lookups.
	end
	board.RefreshAt = os.clock() + Config.LeaderboardRefreshSeconds
	board.Refreshing = false
end

function Board.Submit(self: Leaderboard, player: Player, value: number)
	assert(
		typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players,
		"Expected a current Player"
	)
	assert(validValue(value), "Leaderboard value must be a nonnegative safe integer")
	if closing or (self.Best[player.UserId] ~= nil and value <= self.Best[player.UserId]) then
		return
	end
	self.Best[player.UserId] = value
	self.Pending[player.UserId] = value
	self.NextWrite[player.UserId] = self.NextWrite[player.UserId]
		or os.clock() + Config.LeaderboardWriteSeconds
end

function Board.GetTop(self: Leaderboard): { Entry }
	local copy: { Entry } = {}
	for _, entry in self.Top do
		table.insert(copy, table.clone(entry))
	end
	return copy
end

local GlobalLeaderboard = {}
function GlobalLeaderboard.New(name: string): Leaderboard
	assert(
		typeof(name) == "string" and #name > 0 and #name <= 50,
		"Expected a board name of 1-50 characters"
	)
	if not boards[name] then
		boards[name] = setmetatable({
			Name = name,
			Store = nil,
			Best = {},
			Pending = {},
			NextWrite = {},
			Busy = {},
			Top = {},
			Refreshing = false,
			RefreshAt = 0,
		}, Board)
	end
	return boards[name]
end

task.spawn(function()
	while not closing do
		for _, board in boards do
			for userId in board.Pending do
				task.spawn(flush, board, userId, false)
			end
			if memoryOnly or os.clock() >= board.RefreshAt then
				task.spawn(refresh, board)
			end
		end
		task.wait(Config.LeaderboardPollSeconds)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	for _, board in boards do
		task.spawn(flush, board, player.UserId, true)
	end
end)

game:BindToClose(function()
	closing = true
	deadline = os.clock() + Config.LeaderboardShutdownSeconds
	repeat
		local pending = false
		for _, board in boards do
			for userId in board.Pending do
				pending = true
				if not board.Busy[userId] then
					task.spawn(flush, board, userId, true)
				end
			end
		end
		if not pending then
			break
		end
		task.wait(Config.LeaderboardPollSeconds)
	until os.clock() >= deadline
end)

return table.freeze(GlobalLeaderboard)
