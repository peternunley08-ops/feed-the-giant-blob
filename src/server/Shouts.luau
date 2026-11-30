--!strict
-- Preset Blob Shouts (Masterplan 5.5). The client sends only a preset number from 1 to 6,
-- never text. The server stamps ShoutIndex and an increasing ShoutId on the player, and every
-- client shows the matching preset bubble over that player's blob.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local ShoutAnnounceMath = require(ReplicatedStorage.Shared.ShoutAnnounceMath)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Shouts = {}

local lastShout: { [Player]: number } = {}
local nextId = 0
local lastServerAnnounceAt: number? = nil
local serverAnnounceId = 0

local function validShout(...: any): boolean
	if select("#", ...) ~= 1 then
		return false
	end
	local index = ...
	return typeof(index) == "number"
		and index % 1 == 0
		and index >= 1
		and index <= #Config.Shouts.Messages
end

local function onShout(player: Player, index: number)
	local now = os.clock()
	local last = lastShout[player]
	if last and now - last < Config.Shouts.CooldownSeconds then
		return
	end
	lastShout[player] = now
	nextId += 1
	player:SetAttribute("ShoutIndex", index)
	player:SetAttribute("ShoutId", nextId)
end

function Shouts.AnnounceServer(message: string)
	if typeof(message) ~= "string" or message == "" then
		return
	end
	local now = os.clock()
	if
		not ShoutAnnounceMath.MayAnnounce(
			lastServerAnnounceAt,
			now,
			Config.TwinPopSpotlightCooldownSeconds
		)
	then
		return
	end
	lastServerAnnounceAt = now
	serverAnnounceId += 1
	ReplicatedStorage:SetAttribute("ServerShoutText", message)
	ReplicatedStorage:SetAttribute("ServerShoutId", serverAnnounceId)
end

function Shouts.AnnounceTwinPopSpotlight(playerA: Player, playerB: Player)
	Shouts.AnnounceServer(("Twin POP! %s + %s"):format(playerA.DisplayName, playerB.DisplayName))
end

function Shouts.Init()
	-- RemoteGuard takes whole requests per second, so it allows 1/s and the
	-- Config cooldown above enforces one shout every 2 seconds.
	RemoteGuard.On(RemoteNames.Shout, 1, validShout, onShout)
	Players.PlayerRemoving:Connect(function(player)
		lastShout[player] = nil
	end)
end

return table.freeze(Shouts)
