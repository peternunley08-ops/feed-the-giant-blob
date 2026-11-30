--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Friends = {}
local friends: { [number]: { [number]: boolean } } = {}
local online: { [number]: Player } = {}
local studioTestFriends = false

function Friends.AreFriends(a: Player, b: Player): boolean
	if a == b or online[a.UserId] ~= a or online[b.UserId] ~= b then
		return false
	end
	if RunService:IsStudio() and (Config.TestFriends or studioTestFriends) then
		return true
	end
	local row = friends[a.UserId]
	return row ~= nil and row[b.UserId] == true
end

function Friends.CountInServer(player: Player): number
	local count = 0
	for _, other in online do
		if Friends.AreFriends(player, other) then
			count += 1
		end
	end
	return count
end

local function refresh()
	for _, player in online do
		player:SetAttribute("FriendsInServer", Friends.CountInServer(player))
		-- The client uses this to show friend-only prompts (the blob baby gift).
		local ids = {}
		for _, other in online do
			if Friends.AreFriends(player, other) then
				table.insert(ids, other.UserId)
			end
		end
		player:SetAttribute("FriendIdsInServer", table.concat(ids, ","))
	end
end

local function joined(player: Player)
	local id = player.UserId
	if online[id] == player then
		return
	end
	online[id] = player
	local row = {}
	friends[id] = row
	refresh()
	for otherId, other in online do
		local otherRow = friends[otherId]
		if other ~= player and otherRow then
			task.spawn(function()
				local ok, result = pcall(function()
					return player:IsFriendsWith(otherId)
				end)
				if
					ok
					and result == true
					and friends[id] == row
					and friends[otherId] == otherRow
				then
					row[otherId] = true
					otherRow[id] = true
					refresh()
				end
			end)
		end
	end
end

function Friends.Init()
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(player)
		local id = player.UserId
		online[id] = nil
		friends[id] = nil
		for _, row in friends do
			row[id] = nil
		end
		refresh()
	end)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
end

function Friends.StudioSetTestFriends(enabled: boolean)
	if RunService:IsStudio() then
		studioTestFriends = enabled
		refresh()
	end
end

return table.freeze(Friends)
