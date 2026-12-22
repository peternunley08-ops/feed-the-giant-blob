--!strict
-- First-join starter blob picker (issue #300): validates one of Config.StarterBlobs.Looks,
-- allows setting it once on a brand-new profile, saves to PlayerData and colours the Tier 1 blob.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)

export type StarterState = {
	StarterBlob: string,
	LastOnline: number?,
	Pops: number?,
	Tier: number?,
	Mass: number?,
	BigBangs: number?,
}

local COLORS: { [string]: Color3 } = {}
for _, look in Config.StarterBlobs.Looks do
	COLORS[look.Id] = look.Color
end

local StarterBlob = {}

function StarterBlob.ColorOf(id: any): Color3?
	return if typeof(id) == "string" then COLORS[id] else nil
end

function StarterBlob.IsValidId(id: any): boolean
	return StarterBlob.ColorOf(id) ~= nil
end

-- Normalizes StarterBlob on profile load: returning players who never picked get
-- ReturningId (their old green look) and never see the picker; brand-new profiles stay "" until picked.
function StarterBlob.ResolveOnLoad(data: StarterState): string
	if StarterBlob.IsValidId(data.StarterBlob) then
		return data.StarterBlob
	end
	local returning = (data.LastOnline or 0) > 0
		or (data.Pops or 0) > 0
		or (data.Tier or 1) > 1
		or (data.Mass or 0) > 0
		or (data.BigBangs or 0) > 0
	data.StarterBlob = if returning then Config.StarterBlobs.ReturningId else ""
	return data.StarterBlob
end

-- Applies a first-time starter pick. Returns its Color3 on success, or nil if invalid or already set.
function StarterBlob.TryPick(data: StarterState, id: any): Color3?
	if StarterBlob.IsValidId(data.StarterBlob) then
		return nil
	end
	local color = StarterBlob.ColorOf(id)
	if not color then
		return nil
	end
	data.StarterBlob = id :: string
	return color
end

local function publish(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local id = StarterBlob.ResolveOnLoad(data)
	player:SetAttribute("StarterBlob", id)
	local color = StarterBlob.ColorOf(id)
	if color then
		Blobs.SetStarterLook(player, color)
	end
end

function StarterBlob.Init()
	RemoteGuard.On(RemoteNames.PickStarterBlob, Config.StarterBlobs.RateLimit, function(...: any)
		if select("#", ...) ~= 1 then
			return false
		end
		local id = ...
		return StarterBlob.IsValidId(id)
	end, function(player: Player, id: any)
		local data = PlayerData.Get(player)
		if not data then
			return
		end
		local color = StarterBlob.TryPick(data, id)
		if color then
			player:SetAttribute("StarterBlob", data.StarterBlob)
			Blobs.SetStarterLook(player, color, true)
		end
	end)
	PlayerData.ProfileLoaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end
end

return table.freeze(StarterBlob)
