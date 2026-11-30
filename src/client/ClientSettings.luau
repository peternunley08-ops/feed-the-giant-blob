--!strict
-- Client-only read of the player's saved settings attributes (replicated from the server).

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local ClientSettings = {}

function ClientSettings.LowGraphics(): boolean
	return player:GetAttribute("LowGraphics") == true
end

return table.freeze(ClientSettings)
