--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChristmasVillageLayout = require(ReplicatedStorage.Shared.ChristmasVillageLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local VillageStallMath = require(ReplicatedStorage.Shared.VillageStallMath)
local BonusSources = require(script.Parent.BonusSources)
local PlayerData = require(script.Parent.PlayerData)

local VillageStalls = {}
local settings = Config.Season.Village

local function addStall(
	folder: Folder,
	reward: RemoteEvent,
	name: string,
	action: string,
	position: Vector3,
	cooldown: number,
	rewardKind: string,
	grant: (Player, PlayerData.Data) -> (boolean, string?)
)
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.one
	anchor.Position = position + Vector3.new(0, settings.StallPromptHeight, 0)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = name
	prompt.MaxActivationDistance = settings.StallPromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	-- shortcut: cooldowns last for the play session. Save expiry with the profile if
	-- cooldowns need to carry over between sessions.
	local readyAt: { [Player]: number } = {}
	local nextFeedbackAt: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		readyAt[player] = nil
		nextFeedbackAt[player] = nil
	end)

	prompt.Triggered:Connect(function(player)
		if player.Parent ~= Players then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if not humanoid or humanoid.Health <= 0 or not root then
			return
		end
		if not ((root.Position - anchor.Position).Magnitude <= settings.StallPromptDistance) then
			return
		end

		local now = workspace:GetServerTimeNow()
		if now < (nextFeedbackAt[player] or 0) then
			return
		end
		nextFeedbackAt[player] = now + settings.StallFeedbackInterval

		local remaining = (readyAt[player] or 0) - now
		if remaining > 0 then
			reward:FireClient(
				player,
				anchor.Position,
				string.format("%s ready in %ds", name, math.ceil(remaining)),
				rewardKind
			)
			return
		end

		local data = PlayerData.Get(player)
		if not data then
			return
		end
		readyAt[player] = now + cooldown
		local granted, text = grant(player, data)
		if not granted then
			readyAt[player] = nil
		end
		if text then
			reward:FireClient(player, anchor.Position, text, rewardKind)
		end
	end)

	anchor.Parent = folder
end

function VillageStalls.Init()
	if not Config.Season.Christmas then
		return
	end

	-- Reuse the floating text and sounds for Golden Snacks and Coin Bags.
	local reward =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.DropReward) :: RemoteEvent
	local cocoaPosition, cookiesPosition = ChristmasVillageLayout.stallPositions(settings.Center)
	local folder = Instance.new("Folder")
	folder.Name = "VillageStalls"
	addStall(
		folder,
		reward,
		"Hot Cocoa",
		"Sip cocoa",
		cocoaPosition,
		settings.CocoaCooldownSeconds,
		"GoldenSnack",
		function(player)
			if not BonusSources.GrantYum(player, settings.CocoaYumSeconds) then
				return false, "Yum boost already active!"
			end
			return true, string.format("Cozy! Yum boost %ds", settings.CocoaYumSeconds)
		end
	)
	addStall(
		folder,
		reward,
		"Cookies",
		"Grab a cookie",
		cookiesPosition,
		settings.CookieCooldownSeconds,
		"CoinBag",
		function(player, data)
			local coins = VillageStallMath.cookieCoins(
				data.Tier,
				settings.CookieCoinsPerTier,
				settings.CookieMinCoins,
				settings.CookieMaxCoins
			)
			if PlayerData.AddCash(player, coins) then
				return true, string.format("+%d coins", coins)
			end
			return false, nil
		end
	)
	folder.Parent = workspace
end

-- Shared with HomeAreas (#337): same distance check, cooldown and feedback limit.
VillageStalls.AddStall = addStall

return table.freeze(VillageStalls)
