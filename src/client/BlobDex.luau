--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local StoreUI = require(script.Parent.StoreUI)
local player = Players.LocalPlayer
local BlobDex = {}

function BlobDex.Init()
	local panel = StoreUI.CreatePanel("Blob-dex", 105)
	if not panel then
		return
	end
	local rows: { TextButton } = {}
	for index, name in Config.BlobTiers do
		local row = StoreUI.AddButton(panel, name)
		row.LayoutOrder = index
		row.ZIndex = 3
		row.Interactable = false
		row.AutoButtonColor = false
		rows[index] = row
	end

	local function refresh()
		local encoded = player:GetAttribute("TiersUnlocked")
		local unlocked: { [string]: boolean }? = nil
		if typeof(encoded) == "string" then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(encoded)
			end)
			if ok and typeof(decoded) == "table" then
				unlocked = decoded
			end
		end
		-- The current server only replicates Tier. Tiers unlock in sequence.
		local tier = player:GetAttribute("Tier") :: number? or 1
		for index, name in Config.BlobTiers do
			local isUnlocked = if unlocked then unlocked[name] == true else index <= tier
			rows[index].TextColor3 = if isUnlocked
				then Color3.fromRGB(255, 255, 255)
				else Color3.fromRGB(160, 160, 170)
			rows[index].Text = name .. (if isUnlocked then " - Unlocked" else " - Locked")
		end
	end
	player:GetAttributeChangedSignal("TiersUnlocked"):Connect(refresh)
	player:GetAttributeChangedSignal("Tier"):Connect(refresh)
	refresh()
end

return table.freeze(BlobDex)
