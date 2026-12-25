--!strict
-- Daily Task Board server (issue #298): tracks 3 daily tasks per UTC day on the server,
-- persists state in PlayerData, and pays coins + a free egg via RemoteGuard.
-- Starter chain (issue #363): new players get Config.TaskBoard.Starter steps one at a time;
-- each pays automatically on completion, then the tracker falls back to the daily tasks.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local HomeAreasLayout = require(ReplicatedStorage.Shared.HomeAreasLayout)
local TaskBoardMath = require(ReplicatedStorage.Shared.TaskBoardMath)
local Babies = require(script.Parent.Babies)
local PlayerData = require(script.Parent.PlayerData)
local PrivateState = require(script.Parent.PrivateState)
local RemoteGuard = require(script.Parent.RemoteGuard)
local SafeTick = require(script.Parent.SafeTick)

local Wardrobe = require(script.Parent.Wardrobe)

local TaskBoard = {}
local lastCash: { [Player]: number } = {}
local paying: { [Player]: boolean } = {}
local claiming: { [Player]: boolean } = {}
local watchers: { [Player]: { RBXScriptConnection } } = {}
local claimRemote: RemoteEvent? = nil

local function ensureToday(data: PlayerData.Data, now: number): (TaskBoardMath.TaskState, boolean)
	local today = TaskBoardMath.DayId(now)
	local existing = data.DailyTasks
	if typeof(existing) == "table" and existing.Day == today then
		return existing :: any, false
	end
	local clean = TaskBoardMath.SanitizeState(existing, now)
	data.DailyTasks = clean
	return clean, true
end

local function sync(player: Player, data: PlayerData.Data, now: number)
	local state = ensureToday(data, now)
	local tasks = TaskBoardMath.PickTasks(state.Day)
	local rows = {}
	for index, def in tasks do
		rows[index] = {
			id = def.Id,
			title = def.Title,
			goal = def.Goal,
			progress = TaskBoardMath.ProgressOf(state, def),
			target = def.Target,
			coins = TaskBoardMath.RewardCoins(def, data.Tier),
			claimed = state.Claimed[def.Id] == true,
		}
	end
	local step = TaskBoardMath.ChainStepDef(data.StarterStep)
	local payload = {
		chain = if step
			then {
				id = step.Id,
				title = step.Title,
				goal = step.Goal,
				progress = data.StarterProgress,
				target = step.Target,
				coins = TaskBoardMath.RewardCoins(step, data.Tier),
				step = data.StarterStep,
				total = #Config.TaskBoard.Starter,
			}
			else nil,
		day = state.Day,
		resetAt = TaskBoardMath.ResetAt(state.Day),
		bonusClaimed = state.BonusClaimed,
		bonusReady = TaskBoardMath.CanClaimBonus(tasks, state),
		doneCount = TaskBoardMath.DoneCount(tasks, state),
		activeIndex = TaskBoardMath.ActiveTaskIndex(tasks, state),
		tasks = rows,
	}
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, payload)
	if ok then
		PrivateState.Set(player, "TaskBoardJson", encoded)
	end
end

-- Pays a finished starter step and moves to the next one. Same pay pattern as handleClaim, so
-- reward coins never count toward a "coins" task.
local function payChainStep(player: Player, data: PlayerData.Data, def: TaskBoardMath.ChainStep)
	local coins = TaskBoardMath.RewardCoins(def, data.Tier)
	paying[player] = true
	local paid = PlayerData.AddCash(player, coins)
	paying[player] = nil
	lastCash[player] = data.Cash
	-- shortcut: a full nest (6 eggs) skips the step's egg; the hatch step then waits for any egg.
	if def.Egg then
		Babies.GrantFreeEgg(player)
	end
	data.StarterStep += 1
	data.StarterProgress = 0
	PlayerData.Save(player)
	if claimRemote then
		claimRemote:FireClient(player, "ok", "chain:" .. def.Id, if paid then coins else 0)
	end
end

local function advanceChain(
	player: Player,
	data: PlayerData.Data,
	kind: string,
	amount: number
): boolean
	local def = TaskBoardMath.ChainStepDef(data.StarterStep)
	local after, done = TaskBoardMath.AddChainProgress(def, data.StarterProgress, kind, amount)
	if after == data.StarterProgress and not done then
		return false
	end
	data.StarterProgress = after
	if done and def then
		payChainStep(player, data, def)
	end
	return true
end

local function addProgress(player: Player, kind: string, amount: number)
	if amount <= 0 then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local now = os.time()
	local state, changed = ensureToday(data, now)
	local tasks = TaskBoardMath.PickTasks(state.Day)
	for _, def in tasks do
		if def.Kind == kind then
			local before = TaskBoardMath.ProgressOf(state, def)
			local after = math.min(def.Target, before + math.floor(amount))
			if after ~= before then
				state.Progress[def.Id] = after
				changed = true
			end
		end
	end
	if advanceChain(player, data, kind, amount) then
		changed = true
	end
	if changed then
		sync(player, data, now)
	end
end

function TaskBoard.OnFeed(player: Player)
	addProgress(player, "feed", 1)
end

local function checkPlotVisits(player: Player, data: PlayerData.Data, now: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	local chainStep = TaskBoardMath.ChainStepDef(data.StarterStep)
	if chainStep and chainStep.Kind == "area" and HomeAreasLayout.covers(root.Position) then
		addProgress(player, "area", 1)
	end
	local state, rolled = ensureToday(data, now)
	local tasks = TaskBoardMath.PickTasks(state.Day)
	local needsVisit = false
	for _, def in tasks do
		if def.Kind == "visit" and not TaskBoardMath.IsTaskDone(state, def) then
			needsVisit = true
			break
		end
	end
	if not needsVisit then
		if rolled then
			sync(player, data, now)
		end
		return
	end

	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	local radius = Config.TaskBoard.VisitRadius
	local changed = rolled
	for _, plot in CollectionService:GetTagged("Plot") do
		if plot:IsA("Model") and plot:IsDescendantOf(map) then
			local index = plot:GetAttribute("Index")
			local blob = plot:FindFirstChild("Blob")
			-- Only a plot with someone else's blob on it counts (not empty plots, not your own mid-rebirth).
			local ownerId = blob and blob:GetAttribute("OwnerUserId")
			local isOther = typeof(ownerId) == "number" and ownerId ~= player.UserId
			if typeof(index) == "number" and isOther then
				local key = tostring(math.floor(index))
				if not state.Visited[key] then
					local anchor = plot:FindFirstChild("Pad") or plot:FindFirstChild("PlotSpawn")
					if anchor and anchor:IsA("BasePart") then
						local delta = root.Position - anchor.Position
						if Vector3.new(delta.X, 0, delta.Z).Magnitude <= radius then
							state.Visited[key] = true
							for _, def in tasks do
								if def.Kind == "visit" then
									local before = TaskBoardMath.ProgressOf(state, def)
									local after = math.min(def.Target, before + 1)
									if after ~= before then
										state.Progress[def.Id] = after
										changed = true
									end
								end
							end
						end
					end
				end
			end
		end
	end
	if changed then
		sync(player, data, now)
	end
end

local function handleClaim(player: Player, targetId: string, remote: RemoteEvent)
	if claiming[player] then
		return
	end
	-- Opening the Blob-dex is client-only UI; it can only finish the cheap one-time dex step.
	if targetId == "dex" then
		addProgress(player, "dex", 1)
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local now = os.time()
	local state = ensureToday(data, now)
	local tasks = TaskBoardMath.PickTasks(state.Day)
	claiming[player] = true

	if targetId == "bonus" then
		if not TaskBoardMath.CanClaimBonus(tasks, state) then
			claiming[player] = nil
			sync(player, data, now)
			return
		end
		if not Babies.GrantFreeEgg(player) then
			claiming[player] = nil
			remote:FireClient(player, "nest-full", "bonus", 0)
			return
		end
		Wardrobe.Grant(player, Config.TaskBoard.BonusHatId)
		state.BonusClaimed = true
		claiming[player] = nil
		PlayerData.Save(player)
		sync(player, data, now)
		remote:FireClient(player, "ok", "bonus", 0)
		return
	end

	local chosen: TaskBoardMath.TaskDef? = nil
	for _, def in tasks do
		if def.Id == targetId then
			chosen = def
			break
		end
	end
	if not chosen or not TaskBoardMath.IsTaskReady(state, chosen) then
		claiming[player] = nil
		sync(player, data, now)
		return
	end

	local reward = TaskBoardMath.RewardCoins(chosen, data.Tier)
	paying[player] = true
	local paid = PlayerData.AddCash(player, reward)
	paying[player] = nil
	if not paid then
		claiming[player] = nil
		return
	end
	-- Also advance lastCash synchronously so deferred CashChanged signals never count reward coins.
	lastCash[player] = data.Cash
	state.Claimed[chosen.Id] = true
	claiming[player] = nil
	PlayerData.Save(player)
	sync(player, data, now)
	remote:FireClient(player, "ok", chosen.Id, reward)
end

local function bindPlayer(player: Player)
	local data = PlayerData.Get(player)
	if not data or watchers[player] then
		return
	end
	local now = os.time()
	data.DailyTasks = TaskBoardMath.SanitizeState(data.DailyTasks, now)
	data.StarterStep = TaskBoardMath.ResolveChainStep(data.StarterStep, data.Pops)
	local savedProgress = data.StarterProgress
	data.StarterProgress = if typeof(savedProgress) == "number"
			and savedProgress >= 0
			and savedProgress < math.huge
		then math.floor(savedProgress)
		else 0
	lastCash[player] = data.Cash
	sync(player, data, now)

	local conns: { RBXScriptConnection } = {}
	local function watchIncrease(attribute: string, initial: number, kind: string)
		local previous = initial
		table.insert(
			conns,
			player:GetAttributeChangedSignal(attribute):Connect(function()
				local value = player:GetAttribute(attribute)
				if typeof(value) == "number" and value > previous then
					addProgress(player, kind, value - previous)
				end
				if typeof(value) == "number" then
					previous = value
				end
			end)
		)
	end
	watchIncrease("Pops", data.Pops, "pop")
	watchIncrease("FoodLevel", data.FoodLevel, "upgrade")
	watchIncrease("ArmLevel", data.ArmLevel, "upgrade")
	local hatchStart = player:GetAttribute("LastHatchedEventId")
	watchIncrease(
		"LastHatchedEventId",
		if typeof(hatchStart) == "number" then hatchStart else 0,
		"hatch"
	)
	table.insert(
		conns,
		player:GetAttributeChangedSignal("Tier"):Connect(function()
			local current = PlayerData.Get(player)
			if current then
				sync(player, current, os.time())
			end
		end)
	)
	watchers[player] = conns
end

-- Studio-only helper to fill all 3 daily tasks for quick playtesting.
function TaskBoard.StudioCompleteAll(player: Player)
	if not RunService:IsStudio() then
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local now = os.time()
	local state = ensureToday(data, now)
	for _, def in TaskBoardMath.PickTasks(state.Day) do
		state.Progress[def.Id] = def.Target
	end
	sync(player, data, now)
end

function TaskBoard.Init()
	local remote = ReplicatedStorage.Remotes[RemoteNames.ClaimTask] :: RemoteEvent
	claimRemote = remote
	RemoteGuard.On(RemoteNames.ClaimTask, Config.TaskBoard.RateLimit, function(id: any, ...: any)
		return select("#", ...) == 0 and typeof(id) == "string" and #id > 0 and #id <= 32
	end, function(player: Player, id: string)
		handleClaim(player, id, remote)
	end)

	PlayerData.ProfileLoaded:Connect(bindPlayer)
	PlayerData.CashChanged:Connect(function(player: Player)
		local data = PlayerData.Get(player)
		if not data then
			return
		end
		if not watchers[player] then
			bindPlayer(player)
			return
		end
		local prev = lastCash[player]
		lastCash[player] = data.Cash
		if prev and data.Cash > prev and not paying[player] then
			addProgress(player, "coins", data.Cash - prev)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastCash[player] = nil
		paying[player] = nil
		claiming[player] = nil
		local conns = watchers[player]
		watchers[player] = nil
		if conns then
			for _, conn in conns do
				conn:Disconnect()
			end
		end
	end)

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	task.spawn(function()
		while true do
			task.wait(Config.TaskBoard.PollSeconds)
			SafeTick.Run("TaskBoard", function()
				local now = os.time()
				for _, player in Players:GetPlayers() do
					local data = PlayerData.Get(player)
					if data then
						checkPlotVisits(player, data, now)
					end
				end
			end)
		end
	end)
end

return table.freeze(TaskBoard)
