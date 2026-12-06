--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	local blob, mouth = FoodFx.FindBlob(Players.LocalPlayer.UserId)
	if not blob or not mouth or PopImpact.ReducedMotion() then
		return
	end
	local start = position + Vector3.yAxis * 2
	if coins <= 0 then
		FoodFx.FlyTo(start, foodId, mouth, 1, { blob = blob })
		return
	end

	local coin = Instance.new("Part")
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Config.MegaPop.CoinSize
	coin.Color = Config.MegaPop.CoinColor
	coin.Material = Enum.Material.Neon
	coin.Position = start + Vector3.xAxis
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanTouch = false
	coin.CanQuery = false
	coin.Parent = workspace
	FoodFx.FlyTo(start, foodId, mouth, 1, {
		blob = blob,
		onStep = function(point, progress)
			local offset = Vector3.xAxis * (1 - progress)
			coin.CFrame = CFrame.new(point + offset) * CFrame.Angles(0, progress * 9, 0)
			coin.Size = Config.MegaPop.CoinSize * (1 - progress * 0.75)
		end,
	})
	coin:Destroy()
end)
