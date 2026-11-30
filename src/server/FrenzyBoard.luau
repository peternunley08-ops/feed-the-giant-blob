--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local FrenzyBoardEpisode = require(ReplicatedStorage.Shared.FrenzyBoardEpisode)
local FrenzyFeedRanking = require(ReplicatedStorage.Shared.FrenzyFeedRanking)

local FrenzyBoard = {}

type Episode = {
	active: boolean,
	fed: { [Player]: number },
	lastJson: string?,
	lastPublish: number,
	participants: { Player },
}

local episodes: { [Player]: Episode } = {}
local winnerClearToken: FrenzyBoardEpisode.Tokens = {}
local boardOwner: { [Player]: Player } = {}

local function displayName(player: Player): string
	local name = player.DisplayName
	return if name == "" then player.Name else name
end

local function entriesFor(_owner: Player, episode: Episode): { FrenzyFeedRanking.Entry }
	local rows: { FrenzyFeedRanking.Entry } = {}
	for feeder, amount in episode.fed do
		if feeder.Parent == Players and amount > 0 then
			table.insert(rows, {
				userId = feeder.UserId,
				fed = math.floor(amount),
				name = displayName(feeder),
			})
		end
	end
	return rows
end

local function setJsonForEpisode(owner: Player, players: { Player }, json: string?)
	for _, participant in players do
		if
			participant.Parent == Players
			and (participant == owner or boardOwner[participant] == owner)
		then
			participant:SetAttribute("FrenzyBoardJson", json)
		end
	end
end

local function releaseBoard(player: Player, owner: Player)
	if boardOwner[player] ~= owner then
		return
	end
	boardOwner[player] = nil
	if player.Parent == Players then
		player:SetAttribute("FrenzyBoardJson", nil)
	end
end

local function clearEpisode(owner: Player)
	local episode = episodes[owner]
	if not episode then
		return
	end
	for _, participant in episode.participants do
		releaseBoard(participant, owner)
	end
	episodes[owner] = nil
	FrenzyBoardEpisode.onOwnerRemoved(winnerClearToken, owner.UserId)
end

local function publish(owner: Player, mode: string, force: boolean)
	local episode = episodes[owner]
	if not episode then
		return
	end
	local now = os.clock()
	if not force and now - episode.lastPublish < Config.FrenzyBoardThrottleSeconds then
		return
	end
	local rows = FrenzyFeedRanking.Top(entriesFor(owner, episode), Config.FrenzyBoardRows)
	if #rows == 0 and mode == "live" then
		return
	end
	local payload = {}
	for index, row in rows do
		payload[index] = { u = row.userId, n = row.name, f = row.fed }
	end
	local json = HttpService:JSONEncode({ m = mode, rows = payload })
	if json == episode.lastJson then
		episode.lastPublish = now
		return
	end
	episode.lastJson = json
	episode.lastPublish = now
	setJsonForEpisode(owner, episode.participants, json)
end

local function ensure(owner: Player): Episode
	local episode = episodes[owner]
	if episode then
		return episode
	end
	episode = {
		active = false,
		fed = {},
		lastJson = nil,
		lastPublish = -math.huge,
		participants = { owner },
	}
	episodes[owner] = episode
	return episode
end

local function feederInOtherLiveEpisode(thrower: Player, owner: Player): boolean
	local otherOwner = boardOwner[thrower]
	if not otherOwner or otherOwner == owner then
		return false
	end
	local other = episodes[otherOwner]
	return other ~= nil and other.active
end

function FrenzyBoard.OnFrenzyCount(owner: Player, count: number)
	local existing = episodes[owner]
	if not existing and count < 2 then
		return
	end
	local episode = ensure(owner)
	local wasActive = episode.active
	local transition = FrenzyBoardEpisode.onFrenzyCount(wasActive, count, 2)
	episode.active = transition.nowActive
	if transition.cancelPendingWinnerClear then
		FrenzyBoardEpisode.bumpWinnerClearToken(winnerClearToken, owner.UserId)
	end
	if transition.clearParticipantBoards then
		setJsonForEpisode(owner, episode.participants, nil)
		for _, participant in episode.participants do
			if participant ~= owner then
				boardOwner[participant] = nil
			end
		end
		if owner.Parent == Players then
			owner:SetAttribute("FrenzyBoardJson", nil)
		end
	end
	if transition.resetLiveFeed then
		table.clear(episode.fed)
		episode.lastJson = nil
		episode.participants = { owner }
		-- The owner's own plot owns their board, so it clears with this episode and blocks binding elsewhere.
		boardOwner[owner] = owner
	end
	if transition.beginWinnerHold then
		publish(owner, "winner", true)
		local token = FrenzyBoardEpisode.beginWinnerHold(winnerClearToken, owner.UserId)
		task.delay(Config.FrenzyBoardWinnerSeconds, function()
			if FrenzyBoardEpisode.shouldClearWinnerBoard(winnerClearToken, owner.UserId, token) then
				clearEpisode(owner)
			end
		end)
	elseif transition.nowActive then
		publish(owner, "live", false)
	end
end

function FrenzyBoard.OnThrow(owner: Player, thrower: Player, mass: number)
	local episode = episodes[owner]
	if not episode or not episode.active then
		return
	end
	episode.fed[thrower] = (episode.fed[thrower] or 0) + mass
	local seen = false
	for _, participant in episode.participants do
		if participant == thrower then
			seen = true
			break
		end
	end
	if not seen and not feederInOtherLiveEpisode(thrower, owner) then
		table.insert(episode.participants, thrower)
		boardOwner[thrower] = owner
	end
	publish(owner, "live", false)
end

function FrenzyBoard.OnPlayerRemoving(player: Player)
	if episodes[player] then
		clearEpisode(player)
	end
	winnerClearToken[player.UserId] = nil
	for owner, episode in episodes do
		local removed = episode.fed[player] ~= nil
		if removed then
			episode.fed[player] = nil
		end
		local index = table.find(episode.participants, player)
		if index then
			table.remove(episode.participants, index)
			releaseBoard(player, owner)
		end
		if removed and episode.active then
			publish(owner, "live", true)
		end
	end
end

function FrenzyBoard.Tick()
	local now = os.clock()
	for owner, episode in episodes do
		if episode.active and now - episode.lastPublish >= Config.FrenzyBoardThrottleSeconds then
			publish(owner, "live", true)
		end
	end
end

return table.freeze(FrenzyBoard)
