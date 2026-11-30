--!strict
-- Replicates one BlobMood attribute per plot blob; clients only render it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMoodMath = require(ReplicatedStorage.Shared.BlobMoodMath)
local SafeTick = require(script.Parent.SafeTick)
local Config = require(ReplicatedStorage.Shared.Config)

type Tracker = {
	owner: Player,
	blob: Model,
	awaySeconds: number,
	proudUntil: number,
	bornAt: number,
	lastMood: BlobMoodMath.Mood?,
	lastPops: number,
	popsConn: RBXScriptConnection?,
	fedConn: RBXScriptConnection?,
}

local BlobMoods = {}
local byOwner: { [Player]: Tracker } = {}
local tickAccum = 0

local function characterRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function blobBody(blob: Model): BasePart?
	local body = blob:FindFirstChild("Body")
	return if body and body:IsA("BasePart") then body else nil
end

local function findBlob(owner: Player): Model?
	local map = workspace:FindFirstChild("Map")
	for _, plot in CollectionService:GetTagged("Plot") do
		if map and plot:IsA("Model") and plot:IsDescendantOf(map) then
			local blob = plot:FindFirstChild("Blob")
			if blob and blob:IsA("Model") and blob:GetAttribute("OwnerUserId") == owner.UserId then
				return blob
			end
		end
	end
	return nil
end

local function applyMood(tracker: Tracker, serverNow: number)
	local owner = tracker.owner
	local blob = tracker.blob
	if owner.Parent ~= Players or not blob:IsDescendantOf(workspace) then
		return
	end

	local mass = owner:GetAttribute("Mass")
	local popMass = owner:GetAttribute("PopMass")
	if typeof(mass) ~= "number" or typeof(popMass) ~= "number" then
		return
	end

	local lastFedAttr = blob:GetAttribute("LastFedAt")
	local lastFed = if typeof(lastFedAttr) == "number" then lastFedAttr else nil
	local frenzy = blob:GetAttribute("FrenzyFeeders")
	local frenzyFeeders = if typeof(frenzy) == "number" then math.max(0, math.floor(frenzy)) else 0

	local mood = BlobMoodMath.Choose({
		serverNow = serverNow,
		proudUntil = tracker.proudUntil,
		readyToPop = blob:GetAttribute("ReadyToPop") == true,
		lastFedAt = lastFed,
		awaySeconds = tracker.awaySeconds,
		bornAt = tracker.bornAt,
		mass = mass,
		popMass = popMass,
		frenzyFeeders = frenzyFeeders,
	})

	if mood ~= tracker.lastMood then
		tracker.lastMood = mood
		blob:SetAttribute("BlobMood", mood)
	end
end

local function detach(owner: Player)
	local tracker = byOwner[owner]
	if not tracker then
		return
	end
	byOwner[owner] = nil
	if tracker.popsConn then
		tracker.popsConn:Disconnect()
	end
	if tracker.fedConn then
		tracker.fedConn:Disconnect()
	end
end

local function attach(owner: Player, blob: Model)
	local existing = byOwner[owner]
	if existing and existing.blob == blob then
		return
	end
	detach(owner)

	local serverNow = workspace:GetServerTimeNow()
	local tracker: Tracker = {
		owner = owner,
		blob = blob,
		awaySeconds = 0,
		proudUntil = 0,
		bornAt = serverNow,
		lastMood = nil,
		lastPops = if typeof(owner:GetAttribute("Pops")) == "number"
			then owner:GetAttribute("Pops") :: number
			else 0,
		popsConn = nil,
		fedConn = nil,
	}

	tracker.popsConn = owner:GetAttributeChangedSignal("Pops"):Connect(function()
		local pops = owner:GetAttribute("Pops")
		-- Only a real new POP is Proud; a reset or admin edit must not flash it.
		if typeof(pops) ~= "number" or pops <= tracker.lastPops then
			if typeof(pops) == "number" then
				tracker.lastPops = pops
			end
			return
		end
		tracker.lastPops = pops
		local now = workspace:GetServerTimeNow()
		tracker.bornAt = now
		tracker.proudUntil = now + Config.BlobProudSeconds
		tracker.awaySeconds = 0
		applyMood(tracker, now)
	end)

	tracker.fedConn = blob:GetAttributeChangedSignal("LastFedAt"):Connect(function()
		tracker.awaySeconds = 0
	end)

	byOwner[owner] = tracker
	applyMood(tracker, serverNow)
end

local function refreshOwners()
	local seen: { [Player]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local blob = findBlob(player)
		if blob then
			seen[player] = true
			attach(player, blob)
		end
	end
	for owner in byOwner do
		if not seen[owner] then
			detach(owner)
		end
	end
end

function BlobMoods.Init()
	Players.PlayerRemoving:Connect(detach)
	refreshOwners()

	task.spawn(function()
		while true do
			task.wait(Config.BlobMoodRefreshSeconds)
			SafeTick.Run("BlobMoods", refreshOwners)
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		-- Moods change on whole-second thresholds, so a few checks a second is plenty.
		tickAccum += dt
		if tickAccum < Config.BlobMoodTickSeconds then
			return
		end
		local elapsed = tickAccum
		tickAccum = 0

		local serverNow = workspace:GetServerTimeNow()
		for _, tracker in byOwner do
			local body = blobBody(tracker.blob)
			local root = characterRoot(tracker.owner)
			if
				body
				and root
				and (root.Position - body.Position).Magnitude <= Config.BlobSleepyDistance
			then
				tracker.awaySeconds = 0
			else
				tracker.awaySeconds += elapsed
			end
			applyMood(tracker, serverNow)
		end
	end)
end

return table.freeze(BlobMoods)
