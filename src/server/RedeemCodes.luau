--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CodeValidation = require(ReplicatedStorage.Shared.CodeValidation)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local Wardrobe = require(script.Parent.Wardrobe)

local RedeemCodes = {}

-- Status the client shows: "ok" (plus coins and item given), "used", "expired", "invalid"
-- (not a real code), "error" (save not loaded or the grant failed) or "rate-limited".
local function redeem(player: Player, raw: unknown): (string, number?, string?)
	local code, reward = CodeValidation.Lookup(raw)
	if not code or not reward then
		return "invalid"
	end
	local data = PlayerData.Get(player)
	if not data then
		return "error"
	end
	if data.RedeemedCodes[code] then
		return "used"
	end
	if CodeValidation.IsExpired(reward, os.time()) then
		return "expired"
	end

	local coins, item = reward.Coins, reward.WardrobeItem
	if (coins and coins <= 0) or (item and not Wardrobe.IsItem(item)) or not (coins or item) then
		return "invalid"
	end

	-- Reserve the code before publishing rewards. These grant paths do not yield.
	data.RedeemedCodes[code] = true
	if coins and not PlayerData.AddCash(player, coins) then
		data.RedeemedCodes[code] = nil
		return "error"
	end
	if item then
		Wardrobe.Grant(player, item)
	end
	-- ProfileStore saves the reward and its redemption marker in the same profile.
	PlayerData.Save(player)
	return "ok", coins, item
end

function RedeemCodes.Init()
	local remote = ReplicatedStorage.Remotes[RemoteNames.RedeemCode] :: RemoteEvent
	RemoteGuard.On(RemoteNames.RedeemCode, Config.RedeemCodeRateLimit, function()
		-- The handler validates the payload so invalid attempts get a reply.
		return true
	end, function(player, raw, ...)
		if select("#", ...) == 0 then
			remote:FireClient(player, redeem(player, raw))
		else
			remote:FireClient(player, "invalid")
		end
	end, function(player)
		remote:FireClient(player, "rate-limited")
	end)
end

return table.freeze(RedeemCodes)
