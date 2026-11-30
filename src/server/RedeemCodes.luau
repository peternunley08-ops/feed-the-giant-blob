--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CodeValidation = require(ReplicatedStorage.Shared.CodeValidation)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Wardrobe = require(script.Parent.Wardrobe)

local RedeemCodes = {}

local function redeem(player: Player, raw: unknown): string
	local code, reward = CodeValidation.Lookup(raw)
	local data = PlayerData.Get(player)
	if not code or not reward or not data then
		return "invalid"
	end
	if data.RedeemedCodes[code] then
		return "used"
	end

	local coins, item = reward.Coins, reward.WardrobeItem
	if (coins and coins <= 0) or (item and not Wardrobe.IsItem(item)) or not (coins or item) then
		return "invalid"
	end

	-- Reserve the code before publishing rewards. These grant paths do not yield.
	data.RedeemedCodes[code] = true
	if coins and not PlayerData.AddCash(player, coins) then
		data.RedeemedCodes[code] = nil
		return "invalid"
	end
	if item then
		Wardrobe.Grant(player, item)
	end
	-- ProfileStore saves the reward and its redemption marker in the same profile.
	PlayerData.Save(player)
	return "ok"
end

function RedeemCodes.Init()
	local remote = ReplicatedStorage.Remotes[RemoteNames.RedeemCode] :: RemoteEvent
	RemoteGuard.On(RemoteNames.RedeemCode, Config.RedeemCodeRateLimit, function()
		-- The handler validates the payload so invalid attempts get a reply.
		return true
	end, function(player, raw, ...)
		local status = if select("#", ...) == 0 then redeem(player, raw) else "invalid"
		remote:FireClient(player, status)
	end, function(player)
		remote:FireClient(player, "rate-limited")
	end)
end

return table.freeze(RedeemCodes)
