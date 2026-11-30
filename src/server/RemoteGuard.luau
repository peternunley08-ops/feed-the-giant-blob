--!strict
--[[
Server usage (register each name once; validators receive only the client arguments):

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local RemoteGuard = require(script.Parent.RemoteGuard)
RemoteGuard.On(RemoteNames.Ping, 2, function(...)
	return select("#", ...) == 0
end, function(player)
	-- Handle the validated request here using server-owned state.
end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end
assert(remotesFolder:IsA("Folder"), "ReplicatedStorage.Remotes must be a Folder")

local remotes: { [string]: RemoteEvent } = {}
for _, name in RemoteNames do
	local remote = remotesFolder:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotesFolder
	end
	assert(remote:IsA("RemoteEvent"), name .. " must be a RemoteEvent")
	remotes[name] = remote
end

type RateWindow = {
	times: { number },
	nextIndex: number,
}

local counters: { [string]: { [Player]: RateWindow } } = {}

Players.PlayerRemoving:Connect(function(player: Player)
	for _, windows in counters do
		windows[player] = nil
	end
end)

local RemoteGuard = {}

function RemoteGuard.On(
	name: string,
	maxPerSecond: number,
	validate: (...any) -> boolean,
	handler: (player: Player, ...any) -> (),
	onRateLimited: ((player: Player) -> ())?
)
	local remote = remotes[name]
	assert(remote, "Unknown remote: " .. name)
	assert(not counters[name], "Remote already registered: " .. name)
	assert(
		maxPerSecond > 0
			and maxPerSecond < math.huge
			and (maxPerSecond < 1 or maxPerSecond % 1 == 0),
		"maxPerSecond must be positive and finite, and a whole number for rates above 1"
	)

	local capacity = math.max(1, maxPerSecond)
	local windowSeconds = capacity / maxPerSecond
	local windows: { [Player]: RateWindow } = {}
	counters[name] = windows

	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if player.Parent ~= Players then
			return
		end

		local window = windows[player]
		if not window then
			window = { times = {}, nextIndex = 1 }
			windows[player] = window
		end

		-- A bounded ring records attempts in a rolling window, including invalid requests.
		local now = os.clock()
		local oldest = window.times[window.nextIndex]
		if oldest and now - oldest < windowSeconds then
			if onRateLimited then
				onRateLimited(player)
			end
			return
		end
		window.times[window.nextIndex] = now
		window.nextIndex = window.nextIndex % capacity + 1

		local ok, valid = pcall(validate, ...)
		if not ok or valid ~= true or player.Parent ~= Players then
			return
		end

		handler(player, ...)
	end)
end

return table.freeze(RemoteGuard)
