--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnowflakeHuntMath = require(ReplicatedStorage.Shared.SnowflakeHuntMath)
local FrenzyFx = require(script.Parent.FrenzyFx)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)

local TAG = "SnowflakeHuntFlake"
local player = Players.LocalPlayer

if not Config.Season.Christmas then
	return
end

local chip = Instance.new("TextLabel")
chip.Name = "SnowflakeHuntChip"
chip.LayoutOrder = 14
chip.Size = UDim2.new(1, 0, 0, 24)
chip.BackgroundColor3 = Color3.fromRGB(36, 56, 92)
chip.BackgroundTransparency = 0.12
chip.TextColor3 = Color3.fromRGB(255, 236, 170)
chip.Font = Enum.Font.GothamBold
chip.TextSize = 14
chip.Visible = false
chip.Active = false
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = chip
local chipLimit = Instance.new("UISizeConstraint")
chipLimit.MaxSize = Vector2.new(360, 24)
chipLimit.Parent = chip
chip.Parent = PopupQueue.TopBanners()

local function fadeFlake(flake: BasePart)
	TweenService:Create(flake, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	flake.CanTouch = false
end

local function currentMask(): number
	local value = player:GetAttribute("SnowflakeMask")
	return if typeof(value) == "number" then value else 0
end

local function refresh(mask: number)
	local count = SnowflakeHuntMath.collectedCount(mask)
	-- Always shown so players know the hunt exists; the finished line names the prize.
	chip.Text = if SnowflakeHuntMath.isComplete(mask)
		then ("Glacier Spark unlocked! Snowflakes %d/%d"):format(count, Config.SnowflakeHunt.Count)
		else ("Find golden snowflakes %d/%d"):format(count, Config.SnowflakeHunt.Count)
	chip.Visible = true
	for _, flake in CollectionService:GetTagged(TAG) do
		if flake:IsA("BasePart") then
			local index = flake:GetAttribute("FlakeIndex")
			if typeof(index) == "number" and SnowflakeHuntMath.isCollected(mask, index) then
				fadeFlake(flake)
			end
		end
	end
end

local function hookFlake(flake: BasePart)
	local index = flake:GetAttribute("FlakeIndex")
	if typeof(index) ~= "number" then
		return
	end
	if SnowflakeHuntMath.isCollected(currentMask(), index) then
		fadeFlake(flake) -- replicated after the player already collected it
	end
	flake.Touched:Connect(function(hit: BasePart)
		local character = player.Character
		if character and hit:IsDescendantOf(character) then
			(ReplicatedStorage.Remotes[RemoteNames.CollectSnowflake] :: RemoteEvent):FireServer(
				index
			)
		end
	end)
end

for _, flake in CollectionService:GetTagged(TAG) do
	if flake:IsA("BasePart") then
		hookFlake(flake)
	end
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(hookFlake)

refresh(currentMask())
player:GetAttributeChangedSignal("SnowflakeMask"):Connect(function()
	refresh(currentMask())
end)

local remote = ReplicatedStorage.Remotes[RemoteNames.CollectSnowflake] :: RemoteEvent
remote.OnClientEvent:Connect(function(index: number, _coins: number, finished: boolean)
	for _, flake in CollectionService:GetTagged(TAG) do
		if flake:IsA("BasePart") and flake:GetAttribute("FlakeIndex") == index then
			fadeFlake(flake)
			if finished then
				FrenzyFx.Confetti(flake.Position)
			end
			break
		end
	end
	SoundFx.CoinDing(1)
end)
