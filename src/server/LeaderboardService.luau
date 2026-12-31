--!strict

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local settings = require(ReplicatedStorage.Shared.Config).PlazaLeaderboards
local Ranking = require(ReplicatedStorage.Shared.LeaderboardRanking)
local SafeTick = require(script.Parent.SafeTick)
local ProfileStore = require(script.Parent.Packages.ProfileStore)

type Scores = { Pops: number, Size: number }
local LeaderboardService = {}
local stores: { [string]: OrderedDataStore } = {}
local pending: { [number]: Scores } = {}
local names: { [number]: string } = {}
local closing = false

local storeSuffix = if RunService:IsStudio() then "V1_Studio" else "V1"

local function available(): boolean
	return not RunService:IsStudio() or ProfileStore.DataStoreState == "Access"
end

local function retry<T>(operation: () -> T): T?
	for attempt = 1, settings.Attempts do
		local ok, result = pcall(operation)
		if ok then
			return result
		end
		if attempt < settings.Attempts then
			task.wait(settings.BackoffSeconds * 2 ^ (attempt - 1))
		end
	end
	return nil
end

local function storeFor(stat: string): OrderedDataStore?
	if not stores[stat] then
		stores[stat] = retry(function()
			return DataStoreService:GetOrderedDataStore("Plaza" .. stat .. storeSuffix)
		end)
	end
	return stores[stat]
end

function LeaderboardService.Submit(userId: number, pops: number, size: number)
	if userId <= 0 or not available() then
		return
	end
	local previous = pending[userId]
	if previous and pops <= previous.Pops and size <= previous.Size then
		return
	end
	pending[userId] = {
		Pops = math.max(pops, if previous then previous.Pops else 0),
		Size = math.max(size, if previous then previous.Size else 0),
	}
	if previous then
		return
	end
	task.spawn(function()
		repeat
			local scores = pending[userId]
			for stat, score in scores do
				if score > 0 and score <= 2 ^ 53 - 1 and score % 1 == 0 then
					local store = storeFor(stat)
					if store then
						retry(function()
							return store:UpdateAsync(tostring(userId), function(old)
								return if old == nil or score > old then score else nil
							end)
						end)
					end
				end
			end
		until scores == pending[userId]
		pending[userId] = nil
	end)
end

local function refresh(snapshot: StringValue)
	local store = storeFor(snapshot.Name)
	local page = if store
		then retry(function()
			return store:GetSortedAsync(false, settings.Rows, 1):GetCurrentPage()
		end)
		else nil
	if not page then
		return
	end
	local rows = Ranking.Rows(page)
	local missing = {}
	for _, row in rows do
		if not names[row.userId] then
			table.insert(missing, row.userId)
		end
	end
	if #missing > 0 then
		local users = retry(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		for _, user in users or {} do
			names[user.Id] = user.DisplayName
		end
	end
	for _, row in rows do
		if not names[row.userId] then
			names[row.userId] = retry(function()
				return Players:GetNameFromUserIdAsync(row.userId)
			end)
		end
		row.name = names[row.userId] or "Roblox player"
	end
	snapshot.Value = HttpService:JSONEncode(rows)
end

function LeaderboardService.Init(submitOnline: () -> ())
	local folder = Instance.new("Folder")
	folder.Name = "PlazaLeaderboards"
	for _, stat in { "Pops", "Size" } do
		local snapshot = Instance.new("StringValue")
		snapshot.Name = stat
		snapshot.Parent = folder
		task.spawn(function()
			while
				RunService:IsStudio()
				and ProfileStore.DataStoreState == "NotReady"
				and not closing
			do
				task.wait()
			end
			while not closing and available() do
				SafeTick.Run("LeaderboardRefresh", function()
					refresh(snapshot)
				end)
				task.wait(settings.RefreshSeconds)
			end
		end)
	end
	folder.Parent = ReplicatedStorage

	task.spawn(function()
		while not closing do
			task.wait(settings.WriteSeconds)
			SafeTick.Run("LeaderboardWrite", function()
				if not closing then
					submitOnline()
				end
			end)
		end
	end)
	game:BindToClose(function()
		closing = true
		submitOnline()
		-- Let ProfileStore's last-save callbacks submit profiles it already released.
		repeat
			task.wait()
		until next(pending) == nil
	end)
end

return table.freeze(LeaderboardService)
