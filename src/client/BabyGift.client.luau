--!strict
-- Blob baby gift prompts (idea #22): a prompt on each friend's plot, hidden once you have
-- gifted today. The server decides everything; this only shows the prompt and sends the tap.
-- The banner comes from InviterThanksFx.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BabyGiftMath = require(ReplicatedStorage.Shared.BabyGiftMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

local player = Players.LocalPlayer
local settings = Config.BabyGift
local giftRemote =
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.GiftBaby) :: RemoteEvent
local prompts: { [BasePart]: ProximityPrompt } = {}

-- Asked here, not published by the server, so no one else can read your friend list.
-- shortcut: a failed lookup counts as "not a friend" for the session, like server/Friends.
local friendCache: { [number]: boolean } = {}
local asked: { [number]: boolean } = {}
local sync: () -> ()

local function isFriend(userId: number): boolean
	if userId == player.UserId then
		return false
	end
	if RunService:IsStudio() and Config.TestFriends then
		return true
	end
	if not asked[userId] then
		asked[userId] = true
		task.spawn(function()
			local ok, result = pcall(function()
				return player:IsFriendsWith(userId)
			end)
			if ok and result == true then
				friendCache[userId] = true
				sync()
			end
		end)
	end
	return friendCache[userId] == true
end

local function newPrompt(pad: BasePart): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Gift a blob baby"
	prompt.KeyboardKeyCode = Enum.KeyCode.G
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.MaxActivationDistance = settings.PromptDistance
	prompt.RequiresLineOfSight = false
	-- A short hold keeps a stray tap from using up today's gift.
	prompt.HoldDuration = settings.HoldSeconds
	prompt.Triggered:Connect(function()
		local friendId = prompt:GetAttribute("FriendId")
		if typeof(friendId) == "number" then
			giftRemote:FireServer(friendId)
		end
	end)
	prompt.Parent = pad
	return prompt
end

-- Maps each friend's plot spawn pad to that friend's user id.
local function friendPads(): { [BasePart]: number }
	local pads: { [BasePart]: number } = {}
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		local ownerId = if blob then blob:GetAttribute("OwnerUserId") else nil
		if typeof(ownerId) == "number" and isFriend(ownerId) then
			for _, part in plot:GetDescendants() do
				if part:IsA("BasePart") and CollectionService:HasTag(part, "PlotSpawn") then
					pads[part] = ownerId
					break
				end
			end
		end
	end
	return pads
end

function sync()
	local today = BabyGiftMath.PacificDay(workspace:GetServerTimeNow())
	local wanted = if player:GetAttribute("BabyGiftDay") == today then {} else friendPads()
	for pad, prompt in prompts do
		if wanted[pad] == nil then
			prompt:Destroy()
			prompts[pad] = nil
		end
	end
	for pad, ownerId in wanted do
		local prompt = prompts[pad] or newPrompt(pad)
		prompts[pad] = prompt
		prompt:SetAttribute("FriendId", ownerId)
		local owner = Players:GetPlayerByUserId(ownerId)
		prompt.ObjectText = if owner then owner.DisplayName else ""
	end
end

player:GetAttributeChangedSignal("BabyGiftDay"):Connect(sync)
-- shortcut: polling picks up plots that appear or change owner, and the midnight reset. Switch to
-- tag and attribute signals if the poll ever shows in the profiler.
while true do
	sync()
	task.wait(settings.PollSeconds)
end
