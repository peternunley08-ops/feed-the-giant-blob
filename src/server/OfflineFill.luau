--!strict
-- Snack-While-Away (F3): the blob keeps filling while its owner is offline.
-- Server only: elapsed time comes from os.time() and the saved LastOnline, never the client.
-- No coins are earned offline. The result reaches the client as player attributes
-- (read by src/client/WelcomeBack.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local OfflineMath = require(ReplicatedStorage.Shared.OfflineMath)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)

-- Studio only: set this number attribute on ServerScriptService.Server in edit mode, then
-- press Play. The join treats LastOnline as that many seconds ago (negative = in the future).
local STUDIO_SECONDS_AGO_ATTRIBUTE = "StudioLastOnlineSecondsAgo"

-- Data tables of players whose offline fill already ran this session.
local tracked: { [Player]: PlayerData.Data } = {}
local reportCount = 0

local OfflineFill = {}

local function report(player: Player, seconds: number, massGained: number, full: boolean)
	reportCount += 1
	player:SetAttribute("OfflineSeconds", seconds)
	player:SetAttribute("OfflineMassGained", massGained)
	player:SetAttribute("OfflineFull", full)
	-- Set last: the client reacts to this one and reads the three above.
	player:SetAttribute("OfflineReportId", reportCount)
end

local function savedLastOnline(data: PlayerData.Data): number
	local server = script.Parent
	local secondsAgo = if server then server:GetAttribute(STUDIO_SECONDS_AGO_ATTRIBUTE) else nil
	if RunService:IsStudio() and typeof(secondsAgo) == "number" and secondsAgo == secondsAgo then
		return os.time() - secondsAgo
	end
	return data.LastOnline
end

-- Adds the offline mass for `lastOnline` and stamps LastOnline to now.
-- Returns the away seconds, the mass gained and whether the blob is now full.
local function fill(
	player: Player,
	data: PlayerData.Data,
	lastOnline: number
): (number, number, boolean)
	local now = os.time()
	local popMass = BlobMath.PopMass(data.Tier)
	local away = 0
	if
		typeof(lastOnline) == "number"
		and lastOnline == lastOnline
		and lastOnline > 0
		and lastOnline < math.huge
	then
		-- A future timestamp (clock skew or a bad save) clamps to 0: no gain, no error.
		away = math.clamp(now - lastOnline, 0, Config.OfflineShownMaxSeconds)
	end
	data.LastOnline = now

	-- Same clamp Blobs applies on spawn, so a bad save can never count as gained mass.
	local before = if typeof(data.Mass) == "number" and data.Mass == data.Mass
		then math.clamp(data.Mass, 0, popMass)
		else 0
	data.Mass = before
	local gain = math.floor(OfflineMath.Gain(away, popMass))
	if gain > 0 then
		-- Blobs.AddMass caps at PopMass and redraws the blob. Without a spawned blob
		-- (no free plot) it does nothing, so the same cap is applied to the data here.
		Blobs.AddMass(player, gain)
		if data.Mass == before then
			data.Mass = math.min(before + gain, popMass)
		end
	end
	return away, data.Mass - before, data.Mass >= popMass
end

local function onProfileReady(player: Player)
	local data = PlayerData.Get(player)
	if tracked[player] or not data or player.Parent ~= Players then
		return
	end
	tracked[player] = data
	local lastOnline = savedLastOnline(data)
	local away, massGained, full = fill(player, data, lastOnline)
	-- LastOnline 0 is a brand-new profile: no card.
	if lastOnline ~= 0 and away >= Config.OfflineCardMinSeconds then
		report(player, away, massGained, full)
	end
end

-- Studio command-bar helper: pretend the player left `secondsAgo` seconds ago, then rerun the
-- fill and the card in place without rejoining. Does nothing outside Studio.
function OfflineFill.StudioReplay(player: Player, secondsAgo: number)
	local data = tracked[player]
	if not RunService:IsStudio() or not data or typeof(secondsAgo) ~= "number" then
		return
	end
	local lastOnline = os.time() - secondsAgo
	local away, massGained, full = fill(player, data, lastOnline)
	if away >= Config.OfflineCardMinSeconds then
		report(player, away, massGained, full)
	end
end

local function stampAll()
	local now = os.time()
	for player, data in tracked do
		if PlayerData.Get(player) == data then
			data.LastOnline = now
		end
	end
end

local function stampTrackedOnShutdown()
	local now = os.time()
	for _, data in tracked do
		data.LastOnline = now
	end
end

function OfflineFill.Init()
	-- CashChanged fires once when a profile loads, and Blobs spawns the blob in its own
	-- handler. Deferring lets that spawn (with its tier and mass clamp) run before the fill.
	PlayerData.CashChanged:Connect(function(player)
		if not tracked[player] then
			task.defer(onProfileReady, player)
		end
	end)
	for _, player in Players:GetPlayers() do
		task.defer(onProfileReady, player)
	end

	-- ProfileStore saves this same data table after PlayerData ends the session, so the
	-- stamp is included whichever PlayerRemoving handler runs first.
	Players.PlayerRemoving:Connect(function(player)
		local data = tracked[player]
		tracked[player] = nil
		if data then
			data.LastOnline = os.time()
		end
	end)

	game:BindToClose(stampTrackedOnShutdown)

	task.spawn(function()
		while true do
			task.wait(Config.OfflineStampSeconds)
			stampAll()
		end
	end)
end

return table.freeze(OfflineFill)
