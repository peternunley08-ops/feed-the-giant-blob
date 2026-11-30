--!strict
-- Blob baby gift (idea #22): once per Pacific day a player leaves a friend in the same server
-- a blob baby. The friend gets coins and a banner; the giver gets a small thank-you.
-- The server checks everything: friendship, same server, distance, and the saved daily limit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BabyGiftMath = require(ReplicatedStorage.Shared.BabyGiftMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Blobs = require(script.Parent.Blobs)
local Friends = require(script.Parent.Friends)
local PlayerData = require(script.Parent.PlayerData)
local Referrals = require(script.Parent.Referrals)
local RemoteGuard = require(script.Parent.RemoteGuard)

local BabyGift = {}
local settings = Config.BabyGift

local function displayName(player: Player): string
	return if player.DisplayName == "" then player.Name else player.DisplayName
end

local function distanceToPlot(giver: Player, friend: Player): number?
	local info = Blobs.PlotOf(friend)
	local humanoid = if giver.Character
		then giver.Character:FindFirstChildOfClass("Humanoid")
		else nil
	local root = if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
	if not info or not root then
		return nil
	end
	return (root.Position - info.spawn.Position).Magnitude
end

local function gift(giver: Player, friendId: number)
	local friend = Players:GetPlayerByUserId(friendId)
	local giverData = PlayerData.Get(giver)
	if not friend or not giverData or not PlayerData.Get(friend) then
		return
	end
	local now = os.time()
	local ok = BabyGiftMath.Check({
		GiverId = giver.UserId,
		FriendId = friendId,
		AreFriends = Friends.AreFriends(giver, friend),
		Distance = distanceToPlot(giver, friend),
		MaxDistance = settings.MaxDistance,
		LastGiftDay = giverData.BabyGiftDay,
		Now = now,
	})
	-- Pay the friend first: if that fails (full wallet) the giver keeps today's gift.
	if not ok or not PlayerData.AddCash(friend, settings.FriendCoins) then
		return
	end
	giverData.BabyGiftDay = BabyGiftMath.PacificDay(now)
	giver:SetAttribute("BabyGiftDay", giverData.BabyGiftDay)
	Referrals.ShowToast(
		friend,
		`{displayName(giver)} left you a blob baby! +{settings.FriendCoins}`
	)
	-- The thank-you is a bonus, so a failed payment does not undo the gift.
	if PlayerData.AddCash(giver, settings.GiverCoins) then
		Referrals.ShowToast(giver, `Thanks for sharing a blob baby! +{settings.GiverCoins}`)
	end
end

function BabyGift.Init()
	-- The client hides the prompt once today's gift is used.
	local function publish(player: Player)
		local data = PlayerData.Get(player)
		if data then
			player:SetAttribute("BabyGiftDay", data.BabyGiftDay)
		end
	end
	PlayerData.ProfileLoaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end
	RemoteGuard.On(RemoteNames.GiftBaby, 1, function(friendId, ...)
		return select("#", ...) == 0
			and typeof(friendId) == "number"
			and friendId > 0
			and friendId % 1 == 0
	end, gift)
end

return table.freeze(BabyGift)
