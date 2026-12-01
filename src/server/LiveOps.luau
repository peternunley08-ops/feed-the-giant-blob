--!strict
--[[
LiveOps (M10): the update clock, the What's new card and the Giant Feast.

Replicated state (attributes on ReplicatedStorage, written only here):
- NextUpdateAt: UTC Unix time of the next weekly update.
- FeastEndsAt: UTC Unix time the current Feast ends (0 or past = no Feast).
Player attributes: WhatsNewVersion (show the card) and LiveOpsAdmin (show the admin button).

A Feast starts three ways, and each one can only extend FeastEndsAt:
1. The weekly window from Schedule: every server checks its own clock each second.
2. An allowlisted admin's AdminFeast request on this server.
3. A MessagingService message from another server's admin request.
]]

local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Schedule = require(ReplicatedStorage.Shared.Schedule)
local SafeTick = require(script.Parent.SafeTick)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

local settings = Config.LiveOps
-- Server clocks can differ a little; allow this much when checking a message's end time.
local CLOCK_SKEW_SECONDS = 30

local LiveOps = {}
local feastEndsAt = 0
local lastAdminFeast = -math.huge
local handled: { [Player]: boolean } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

function LiveOps.IsFeast(): boolean
	return now() < feastEndsAt
end

-- The Feast growth boost. BonusSources adds it to the other temporary buffs (Bonuses rule 1).
function LiveOps.MassMultiplier(): number
	return if LiveOps.IsFeast() then settings.FeastMassMultiplier else 1
end

local function extendFeast(endsAt: number)
	if endsAt > feastEndsAt then
		feastEndsAt = endsAt
		ReplicatedStorage:SetAttribute("FeastEndsAt", endsAt)
	end
end

local function isAdmin(player: Player): boolean
	return player.UserId > 0 and table.find(settings.AdminUserIds, player.UserId) ~= nil
end

-- The admin allowlist check, shared with other admin buttons (the Great Gloop wake).
function LiveOps.IsAdmin(player: Player): boolean
	return isAdmin(player)
end

local function messagingAvailable(): boolean
	-- An unpublished Studio place has no universe, so MessagingService always errors there.
	return game.PlaceId ~= 0
end

local function publishFeast(endsAt: number)
	if not messagingAvailable() then
		warn("[LiveOps] Unpublished place: the Feast started on this server only.")
		return
	end
	for attempt = 1, settings.MessagingRetryAttempts do
		local ok, err = pcall(function()
			MessagingService:PublishAsync(settings.FeastTopic, { EndsAt = endsAt })
		end)
		if ok then
			return
		end
		warn(("[LiveOps] Feast broadcast failed (attempt %d): %s"):format(attempt, tostring(err)))
		if attempt < settings.MessagingRetryAttempts then
			task.wait(settings.MessagingRetrySeconds)
		end
		if now() >= endsAt then
			return
		end
	end
end

local function onFeastMessage(message: any)
	local data = typeof(message) == "table" and message.Data
	local endsAt = typeof(data) == "table" and data.EndsAt
	local t = now()
	-- Even our own servers' messages are checked: a real number, in the future, and no
	-- longer than one admin Feast.
	if
		typeof(endsAt) == "number"
		and endsAt == endsAt
		and endsAt > t
		and endsAt <= t + settings.FeastSeconds + CLOCK_SKEW_SECONDS
	then
		extendFeast(endsAt)
	end
end

local function subscribe()
	if not messagingAvailable() then
		return
	end
	for attempt = 1, settings.MessagingRetryAttempts do
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(settings.FeastTopic, onFeastMessage)
		end)
		if ok then
			return
		end
		warn(("[LiveOps] Feast subscribe failed (attempt %d): %s"):format(attempt, tostring(err)))
		if attempt < settings.MessagingRetryAttempts then
			task.wait(settings.MessagingRetrySeconds * attempt)
		end
	end
	warn("[LiveOps] Not subscribed; admin Feasts from other servers won't reach this one.")
end

local function onAdminFeast(player: Player)
	if not isAdmin(player) then
		return
	end
	-- One broadcast per cooldown per server keeps well inside MessagingService limits.
	local t = now()
	if t - lastAdminFeast < settings.AdminFeastCooldownSeconds then
		return
	end
	lastAdminFeast = t
	local endsAt = t + settings.FeastSeconds
	extendFeast(endsAt)
	publishFeast(endsAt)
end

-- Run the same timed Feast locally during Studio playtests.
function LiveOps.StudioFeast()
	if RunService:IsStudio() then
		extendFeast(now() + settings.FeastSeconds)
	end
end

local function checkWeeklyFeast()
	local t = now()
	local opens, closes = Schedule.FeastWindow(t, settings.FeastStart, settings.FeastWindowMinutes)
	if t >= opens and t < closes then
		extendFeast(closes)
	end
end

local function onProfileReady(player: Player)
	local data = PlayerData.Get(player)
	if handled[player] or not data then
		return
	end
	handled[player] = true
	player:SetAttribute("LiveOpsAdmin", isAdmin(player))

	if Schedule.CompareVersions(Config.Version, data.LastSeenVersion) > 0 then
		-- Marked seen when sent, so the card shows once per version, even after a rejoin.
		data.LastSeenVersion = Config.Version
		if data.TutorialDone or (RunService:IsStudio() and settings.ShowWhatsNewToNewPlayers) then
			player:SetAttribute("WhatsNewVersion", Config.Version)
		end
	end
end

function LiveOps.Init()
	local nextUpdateAt = if settings.NextUpdateOverride > 0
		then settings.NextUpdateOverride
		else Schedule.NextUpdateAt(settings.ReleasedOn, settings.UpdateTime)
	ReplicatedStorage:SetAttribute("NextUpdateAt", nextUpdateAt)
	ReplicatedStorage:SetAttribute("FeastEndsAt", feastEndsAt)

	RemoteGuard.On(RemoteNames.AdminFeast, 1, function(...: any): boolean
		return select("#", ...) == 0
	end, onAdminFeast)

	-- CashChanged fires once the profile loads (later cash changes are ignored here).
	PlayerData.CashChanged:Connect(onProfileReady)
	for _, player in Players:GetPlayers() do
		onProfileReady(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		handled[player] = nil
	end)

	task.spawn(subscribe)
	checkWeeklyFeast()
	task.spawn(function()
		while true do
			task.wait(1)
			SafeTick.Run("LiveOps", checkWeeklyFeast)
		end
	end)

	if RunService:IsStudio() and table.find(settings.AdminUserIds, 0) then
		warn("[LiveOps] Config.LiveOps.AdminUserIds still has the 0 placeholder.")
	end
end

return table.freeze(LiveOps)
