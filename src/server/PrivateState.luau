--!strict
-- Values only one player's own UI reads, like their task board. A player attribute is sent to
-- everyone in the server; these go to their owner alone. PrivateState.client.luau stores them as
-- attributes on that client, so UI code reads them like any other.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
require(script.Parent.RemoteGuard) -- makes the remotes

type Values = { [string]: string | number }

local remote = ReplicatedStorage.Remotes[RemoteNames.PrivateState] :: RemoteEvent
local PrivateState = {}
-- Weak keys: a player's entry goes when the player does.
local sent: { [Player]: Values } = setmetatable({}, { __mode = "k" }) :: any

-- Like player:SetAttribute (an unchanged value is not sent again), but no other player gets it.
function PrivateState.Set(player: Player, name: string, value: string | number)
	local last = sent[player] or {}
	sent[player] = last
	if last[name] ~= value then
		last[name] = value
		remote:FireClient(player, name, value)
	end
end

return table.freeze(PrivateState)
