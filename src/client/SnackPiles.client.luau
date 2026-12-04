--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local FoodFx = require(script.Parent.FoodFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)

local folder = Startup.Wait(workspace, "SnackPiles", "SnackPiles")
local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "SnackPiles")
local request = Startup.Wait(remotes, RemoteNames.TargetSnackPile, "SnackPiles")
local reward = Startup.Wait(remotes, RemoteNames.SnackPileReward, "SnackPiles")
if
	not folder
	or not request
	or not request:IsA("RemoteEvent")
	or not reward
	or not reward:IsA("RemoteEvent")
then
	return
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	local pile = prompt.Parent
	if
		player == Players.LocalPlayer
		and prompt.Name == "SnackPilePrompt"
		and pile
		and pile.Parent == folder
	then
		request:FireServer(pile.Name)
	end
end)

reward.OnClientEvent:Connect(function(position: Vector3, foodId: string, coins: number)
	SoundFx.Play(if coins > 0 then "CoinDing" else "BabySqueak", position)
	local _, mouth = FoodFx.FindBlob(Players.LocalPlayer.UserId)
	if not mouth or PopImpact.ReducedMotion() then
		return
	end
	local coin = Instance.new("Part")
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Config.MegaPop.CoinSize
	coin.Color = Config.MegaPop.CoinColor
	coin.Material = Enum.Material.Neon
	coin.Position = position + Vector3.yAxis * 2
	coin.Transparency = if coins > 0 then 0 else 1
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanTouch = false
	coin.CanQuery = false
	coin.Parent = workspace
	local finish = mouth.Position
	task.defer(FoodFx.FlyTo, coin, foodId, mouth, 1)
	local tween = TweenService:Create(
		coin,
		TweenInfo.new(Config.BlobLife.FlightDuration),
		{ Position = finish, Size = coin.Size * 0.25 }
	)
	tween:Play()
	tween.Completed:Once(function()
		coin:Destroy()
	end)
end)
