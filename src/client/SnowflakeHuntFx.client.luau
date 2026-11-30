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
local DONE_CHIP_SECONDS = 6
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

local function refresh(mask: number, announce: boolean)
	local count = SnowflakeHuntMath.collectedCount(mask)
	local complete = SnowflakeHuntMath.isComplete(mask)
	-- Shown only mid-hunt (the glowing flakes are the hook) so the top stack stays above the hotbar on phones.
	chip.Text = if complete
		then ("Glacier Spark unlocked! Snowflakes %d/%d"):format(count, Config.SnowflakeHunt.Count)
		else ("Find golden snowflakes %d/%d"):format(count, Config.SnowflakeHunt.Count)
	chip.Visible = count > 0 and not complete
	if complete and announce then
		chip.Visible = true
		task.delay(DONE_CHIP_SECONDS, function()
			chip.Visible = false
		end)
	end
	for _, flake in CollectionService:GetTagged(TAG) do
		if flake:IsA("BasePart") then
			local index = flake:GetAttribute("FlakeIndex")
			if typeof(index) == "number" and SnowflakeHuntMath.isCollected(mask, index) then
				fadeFlake(flake)
			end
		end
	end
end

local remote = ReplicatedStorage.Remotes[RemoteNames.CollectSnowflake] :: RemoteEvent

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
			remote:FireServer(index)
		end
	end)
end

for _, flake in CollectionService:GetTagged(TAG) do
	if flake:IsA("BasePart") then
		hookFlake(flake)
	end
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(hookFlake)

refresh(currentMask(), false)
player:GetAttributeChangedSignal("SnowflakeMask"):Connect(function()
	refresh(currentMask(), true)
end)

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
