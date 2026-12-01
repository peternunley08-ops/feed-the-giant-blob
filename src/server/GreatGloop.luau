--!strict
--[[
GreatGloop (M18, issue #80): the server-wide giant blob in the plaza that everyone feeds.

State machine: Sleeping -> Warning (WarningSeconds before a wake) -> Awake (AwakeSeconds)
-> Popped (filled in time) or Napping (time ran out) -> Sleeping. It wakes on the shared UTC
clock (GloopMath.ClockAt), or now when an admin asks (LiveOps admin list, this server only).

The server owns everything that matters. Feeding validates each throw (range, aim, cooldown)
and calls GreatGloop.Feed; this module only accepts fill while the Gloop is awake and counts
every player's hits and fill. Clients read the replicated attributes and draw the rest.

Replicated state (attributes on ReplicatedStorage, written only here):
- GloopState: "Sleeping" | "Warning" | "Awake" | "Popped" | "Napping"
- GloopWakesAt: the next scheduled wake. GloopEndsAt: when this wake ends.
- GloopFill / GloopGoal: whole numbers. GloopRound: counts up at each wake.
- GloopTopJson: [{ n = display name, u = user id, p = percent of the goal }], top first.
  It stays after the round so the plaza sign can thank the top helpers until the next wake.
Player attributes: GloopHits and GloopFill (this round's contribution, for the HUD).

Studio command bar (Play, Server view) to wake it now:
	game.ServerScriptService.Server.GreatGloop:SetAttribute("WakeNow", true)
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GloopMath = require(ReplicatedStorage.Shared.GloopMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SafeTick = require(script.Parent.SafeTick)
local LiveOps = require(script.Parent.LiveOps)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local settings = Config.GreatGloop

export type State = "Sleeping" | "Warning" | "Awake" | "Popped" | "Napping"
export type Helper = { player: Player, hits: number, fill: number }
export type Result = { popped: boolean, goal: number, helpers: { Helper } }

type Contribution = { hits: number, fill: number, name: string, userId: number }

local GreatGloop = {}
local finished = Instance.new("BindableEvent")
-- Fires once per round with a Result, after the state is Popped or Napping.
GreatGloop.Finished = finished.Event

local state: State = "Sleeping"
local round = 0
local fill = 0
local goal = settings.MinGoal
local solo = false
local goalRates: { number } = {}
local endsAt = 0
local resultUntil = 0
-- The scheduled wake already run (so a round that pops early does not restart itself).
local lastScheduledWake = -math.huge
local lastAdminWake = -math.huge
local contributions: { [Player]: Contribution } = {}
local topJson = ""
local initialized = false

local function now(): number
	return workspace:GetServerTimeNow()
end

function GreatGloop.Model(): Model?
	local map = workspace:FindFirstChild("Map")
	local model = map and map:FindFirstChild("Gloop")
	return if model and model:IsA("Model") then model else nil
end

function GreatGloop.Mouth(): BasePart?
	local model = GreatGloop.Model()
	local mouth = model and model:FindFirstChild("Mouth")
	return if mouth and mouth:IsA("BasePart") then mouth else nil
end

function GreatGloop.IsAwake(): boolean
	return state == "Awake" and now() < endsAt
end

local function setState(value: State)
	ReplicatedStorage:SetAttribute("GloopState", value)
	local model = GreatGloop.Model()
	if model then
		model:SetAttribute("Sleeping", value ~= "Awake")
	end
	-- Assign last. A throw while publishing must leave the old state so the tick retries.
	state = value
end

local function rateOf(player: Player): number
	local data = PlayerData.Get(player)
	if not data then
		return 0
	end
	local food = Config.Foods[data.FoodLevel]
	local cooldown = Config.ArmCooldowns[data.ArmLevel]
	return if food and cooldown then GloopMath.Rate(food.Mass, cooldown) else 0
end

-- Snapshot the loaded profiles for goal scaling.
local function refreshGoalRates(players: { Player })
	table.clear(goalRates)
	for _, player in players do
		table.insert(goalRates, rateOf(player))
	end
	goal = GloopMath.Goal(goalRates, solo)
end

local function publishTop()
	local rows: { Contribution } = {}
	for _, entry in contributions do
		if entry.hits > 0 then
			table.insert(rows, entry)
		end
	end
	table.sort(rows, function(a, b)
		return a.fill > b.fill or (a.fill == b.fill and a.userId < b.userId)
	end)
	local top = {}
	for index = 1, math.min(#rows, settings.LeaderboardRows) do
		local entry = rows[index]
		table.insert(top, {
			n = entry.name,
			u = entry.userId,
			p = GloopMath.Percent(entry.fill, goal),
		})
	end
	local encoded = HttpService:JSONEncode(top)
	if encoded ~= topJson then
		topJson = encoded
		ReplicatedStorage:SetAttribute("GloopTopJson", encoded)
	end
end

local function publishFill()
	ReplicatedStorage:SetAttribute("GloopFill", math.floor(fill))
	ReplicatedStorage:SetAttribute("GloopGoal", goal)
end

local function resetPlayer(player: Player)
	player:SetAttribute("GloopHits", 0)
	player:SetAttribute("GloopFill", 0)
end

local function wake(closesAt: number)
	round += 1
	fill = 0
	contributions = {}
	local players = Players:GetPlayers()
	solo = #players <= 1
	refreshGoalRates(players)
	endsAt = closesAt
	for _, player in players do
		resetPlayer(player)
	end
	topJson = ""
	publishTop()
	publishFill()
	ReplicatedStorage:SetAttribute("GloopRound", round)
	ReplicatedStorage:SetAttribute("GloopEndsAt", endsAt)
	setState("Awake")
end

local function finish(popped: boolean)
	-- Feed and the tick can both notice a full bar. Pay once.
	if state ~= "Awake" then
		return
	end
	resultUntil = now() + settings.ResultSeconds
	publishTop()
	publishFill()
	setState(if popped then "Popped" else "Napping")
	local helpers: { Helper } = {}
	for player, entry in contributions do
		if entry.hits > 0 and player.Parent == Players then
			table.insert(helpers, { player = player, hits = entry.hits, fill = entry.fill })
		end
	end
	local result: Result = { popped = popped, goal = goal, helpers = helpers }
	finished:Fire(result)
end

-- Adds one validated throw's mass. Feeding has already checked range, aim and cooldown.
-- False when the Gloop is not awake (the throw then does nothing).
function GreatGloop.Feed(player: Player, mass: number): boolean
	if not GreatGloop.IsAwake() or not (mass > 0 and mass < math.huge) then
		return false
	end
	if fill == 0 then
		-- Include profiles that became ready after wake, then freeze the rate snapshot.
		refreshGoalRates(Players:GetPlayers())
	end
	local entry = contributions[player]
	if not entry then
		local name = if player.DisplayName ~= "" then player.DisplayName else player.Name
		entry = { hits = 0, fill = 0, name = name, userId = player.UserId }
		contributions[player] = entry
	end
	entry.hits += 1
	entry.fill += mass
	fill += mass
	player:SetAttribute("GloopHits", entry.hits)
	player:SetAttribute("GloopFill", math.floor(entry.fill))
	-- Close on the throw that fills the bar, so a throw in the next tick cannot add hits.
	if fill >= goal then
		finish(true)
	end
	return true
end

-- Wakes the Gloop now for a full AwakeSeconds (admin button or Studio). False if it is
-- already awake or still showing a result.
function GreatGloop.WakeNow(): boolean
	if state == "Awake" or state == "Popped" or state == "Napping" then
		return false
	end
	local t = now()
	local clock = GloopMath.ClockAt(t)
	wake(t + settings.AwakeSeconds)
	if clock.phase == "Awake" then
		lastScheduledWake = clock.wakesAt
	end
	return true
end

local function step()
	local t = now()
	local clock = GloopMath.ClockAt(t)
	ReplicatedStorage:SetAttribute(
		"GloopWakesAt",
		if clock.phase == "Awake" then clock.wakesAt + settings.EverySeconds else clock.wakesAt
	)
	-- An admin round or its result may still be active when a scheduled slot starts.
	if
		clock.phase == "Awake"
		and (
			state == "Awake"
			or ((state == "Popped" or state == "Napping") and clock.wakesAt < resultUntil)
		)
	then
		lastScheduledWake = clock.wakesAt
	end
	if state == "Awake" then
		publishTop()
		publishFill()
		if fill >= goal then
			finish(true)
		elseif t >= endsAt then
			finish(false)
		end
		return
	end
	if state == "Popped" or state == "Napping" then
		if t < resultUntil then
			return
		end
		setState("Sleeping")
	end
	if clock.phase == "Awake" and clock.wakesAt ~= lastScheduledWake then
		-- Remember the slot only after wake returns. A throw while waking players
		-- must not skip this hour on the next tick.
		wake(clock.endsAt)
		lastScheduledWake = clock.wakesAt
		return
	end
	local wanted: State = if clock.phase == "Warning" then "Warning" else "Sleeping"
	if state ~= wanted then
		setState(wanted)
	end
end

local function onAdminWake(player: Player)
	if not LiveOps.IsAdmin(player) then
		return
	end
	local t = now()
	if t - lastAdminWake < settings.AdminCooldownSeconds then
		return
	end
	if GreatGloop.WakeNow() then
		lastAdminWake = t
	end
end

function GreatGloop.Init()
	if initialized then
		return
	end
	initialized = true
	setState("Sleeping")
	ReplicatedStorage:SetAttribute("GloopRound", round)
	publishTop()
	publishFill()

	RemoteGuard.On(RemoteNames.AdminGloop, 1, function(...: any): boolean
		return select("#", ...) == 0
	end, onAdminWake)

	if RunService:IsStudio() then
		script:GetAttributeChangedSignal("WakeNow"):Connect(function()
			if script:GetAttribute("WakeNow") == true then
				script:SetAttribute("WakeNow", nil)
				GreatGloop.WakeNow()
			end
		end)
	end

	Players.PlayerAdded:Connect(function(player: Player)
		resetPlayer(player)
		-- A round can become multiplayer once. Departures never switch it back.
		if solo and GreatGloop.IsAwake() and #Players:GetPlayers() >= 2 then
			solo = false
			goal = GloopMath.Goal(goalRates, solo)
			publishFill()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		-- Their fill stays in the bar; they just can't be paid after leaving.
		contributions[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		resetPlayer(player)
	end

	task.spawn(function()
		while true do
			SafeTick.Run("GreatGloop", step)
			task.wait(settings.TickSeconds)
		end
	end)
end

return GreatGloop
