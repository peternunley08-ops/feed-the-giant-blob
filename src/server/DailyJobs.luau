--!strict
--[[
Today's 3 Snack Jobs. Each Pacific day a player gets Config.DailyJobs.JobsPerDay small jobs.
Other server modules call DailyJobs.OnEvent(player, kind) after something real happens
(Feeding, Blobs POP, Drops); there is no client remote, so the client can never claim progress.
Coins are paid here through PlayerData.AddCash. The HUD chip reads the DailyJobsJson attribute.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyJobsMath = require(ReplicatedStorage.Shared.DailyJobsMath)
local PlayerData = require(script.Parent.PlayerData)

type State = { Day: number, Progress: { number } }

local DailyJobs = {}
local settings = Config.DailyJobs

-- True only for exactly JobsPerDay numeric slots. An extra key, a hole, or a non-number resets the day.
local function progressOk(progress: any): boolean
	if typeof(progress) ~= "table" or #progress ~= settings.JobsPerDay then
		return false
	end
	local seen = 0
	for key, value in progress :: { [any]: any } do
		seen += 1
		local index = key
		if
			typeof(index) ~= "number"
			or index ~= math.floor(index)
			or index < 1
			or index > settings.JobsPerDay
			or typeof(value) ~= "number"
			or value ~= value
		then
			return false
		end
	end
	return seen == settings.JobsPerDay
end

-- The saved state for today; a new day or a damaged save starts from zero.
local function stateFor(data: PlayerData.Data, day: number): State
	local saved = data.DailyJobs
	if typeof(saved) == "table" and saved.Day == day and progressOk(saved.Progress) then
		return saved
	end
	local progress: { number } = {}
	for index = 1, settings.JobsPerDay do
		progress[index] = 0
	end
	return { Day = day, Progress = progress }
end

-- The client looks the jobs up by Id in Config, so only Ids and counts are sent.
local function publish(player: Player, jobs: { DailyJobsMath.Job }, progress: { number })
	local jobIds: { string } = {}
	for _, job in jobs do
		table.insert(jobIds, job.Id)
	end
	player:SetAttribute("DailyJobsJson", HttpService:JSONEncode({ ids = jobIds, n = progress }))
end

-- Starts a new day if needed, publishes it, and returns today's state and jobs.
local function load(player: Player, data: PlayerData.Data): (State, { DailyJobsMath.Job })
	local day = DailyJobsMath.PacificDay(os.time())
	local state = stateFor(data, day)
	data.DailyJobs = state
	local jobs = DailyJobsMath.Pick(settings.Pool, day, player.UserId, settings.JobsPerDay)
	publish(player, jobs, state.Progress)
	return state, jobs
end

-- One thing happened for this player. Pays each job it finishes, plus the bonus for the last one.
function DailyJobs.OnEvent(player: Player, kind: string)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local state, jobs = load(player, data)
	local progress, finished = DailyJobsMath.Advance(jobs, state.Progress, kind, 1)
	if #finished > 0 then
		local coins = #finished * settings.CoinsPerJob
		if DailyJobsMath.AllDone(jobs, progress) then
			coins += settings.AllDoneBonus
		end
		if not PlayerData.AddCash(player, coins) then
			-- Could not pay: keep these jobs one short so the next event tries again.
			for _, index in finished do
				progress[index] = jobs[index].Target - 1
			end
		end
	end
	data.DailyJobs = { Day = state.Day, Progress = progress }
	publish(player, jobs, progress)
end

function DailyJobs.Init()
	local function refresh(player: Player)
		local data = PlayerData.Get(player)
		if data then
			load(player, data)
		end
	end
	PlayerData.ProfileLoaded:Connect(refresh)
	for _, player in Players:GetPlayers() do
		refresh(player)
	end
	-- Players who stay on across Pacific midnight get new jobs and zero progress.
	task.spawn(function()
		while true do
			task.wait(settings.RefreshSeconds)
			for _, player in Players:GetPlayers() do
				refresh(player)
			end
		end
	end)
end

return table.freeze(DailyJobs)
