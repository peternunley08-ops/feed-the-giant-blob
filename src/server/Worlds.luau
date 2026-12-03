--!strict
-- Worlds server service (issue #301): sequential coin-gate unlocks saved through PlayerData,
-- rate-limited via RemoteGuard, and server-enforced zone boundaries for locked worlds.
-- Travel panel (issue #333): Go to any owned world; the server checks and moves the character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local SafeTick = require(script.Parent.SafeTick)
local SkyLap = require(script.Parent.SkyLap)

local settings = Config.Worlds
local Worlds = {}
local gateCFrames: { [number]: CFrame } = {}
local lastTravel: { [Player]: number } = {}

local function livingRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	return if humanoid and humanoid.Health > 0 and root then root else nil
end

local function publish(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.UnlockedWorld = WorldMath.SanitizeUnlocked(data.UnlockedWorld)
	player:SetAttribute("UnlockedWorld", data.UnlockedWorld)
end

local function buildGateCFrames()
	local surfaces: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(surfaces, ground)
	end
	for index = 2, WorldMath.Count() do
		local entry = WorldMath.ByIndex(index)
		local base = entry and WorldMath.GateCFrame(entry.Id)
		if base then
			local lift = GroundSnap.fit(GroundSnap.sample({ base.Position }, surfaces))
			gateCFrames[index] = base + Vector3.new(0, lift, 0)
		end
	end
end

local function tryBuy(player: Player, worldId: string)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local unlocked = WorldMath.SanitizeUnlocked(data.UnlockedWorld)
	local ok, _, targetIndex = WorldMath.CanUnlock(unlocked, worldId, data.Cash)
	if not ok or not targetIndex then
		return
	end
	local root = livingRoot(player)
	local gate = gateCFrames[targetIndex]
	if not root or not gate or (root.Position - gate.Position).Magnitude > settings.GateReach then
		return
	end
	local entry = WorldMath.ByIndex(targetIndex)
	if not entry or not PlayerData.AddCash(player, -entry.Price) then
		return
	end
	data.UnlockedWorld = targetIndex
	player:SetAttribute("UnlockedWorld", targetIndex)
	PlayerData.Save(player)
end

-- Ground point and facing for a trip: Spawn is the player's own plot spawn; other worlds land
-- just inside their gate.
-- shortcut: lands at the gate (server-snapped ground; hills are client-built), not the summit;
-- add per-world server spawn pads if players want to arrive on top.
local function travelTarget(player: Player, index: number): (Vector3?, Vector3?)
	if index == 1 then
		local plot = Blobs.PlotOf(player)
		if not plot then
			return nil, nil
		end
		local ground = plot.spawn.Position + Vector3.yAxis * (plot.spawn.Size.Y / 2)
		local toBlob = (plot.blobCenter - ground) * Vector3.new(1, 0, 1)
		return ground, if toBlob.Magnitude > 0.1 then toBlob else plot.spawn.CFrame.LookVector
	end
	local gate = gateCFrames[index]
	if not gate then
		return nil, nil
	end
	local inside = gate * CFrame.new(0, settings.TravelLiftStuds, settings.TravelInsideStuds)
	return inside.Position, -gate.LookVector
end

local function tryTravel(player: Player, worldId: string)
	local data = PlayerData.Get(player)
	local root = livingRoot(player)
	local character = player.Character
	-- A Sky Lap run owns the character until it ends.
	if not data or not root or not character or SkyLap.IsBusy(player) then
		return
	end
	local now = os.clock()
	local ok, _, index = WorldMath.CanTravel(
		data.UnlockedWorld,
		worldId,
		now - (lastTravel[player] or -math.huge),
		settings.TravelCooldownSeconds
	)
	if not ok or not index then
		return
	end
	local ground, look = travelTarget(player, index)
	if not ground or not look then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if humanoid and seat then
		humanoid.Sit = false
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	lastTravel[player] = now
	root.AssemblyLinearVelocity = Vector3.zero
	Blobs.StandAt(character, ground, look)
end

local function enforceZones()
	for _, player in Players:GetPlayers() do
		local root = livingRoot(player)
		if not root then
			continue
		end
		local zone = WorldMath.ZoneIndexAt(root.Position)
		if zone <= 1 then
			continue
		end
		local data = PlayerData.Get(player)
		local unlocked = if data then WorldMath.SanitizeUnlocked(data.UnlockedWorld) else 1
		if zone > unlocked then
			local gate = gateCFrames[zone]
			local character = player.Character
			if gate and character then
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(gate * CFrame.new(0, 3, -settings.PushOutStuds))
			end
		end
	end
end

function Worlds.Init()
	buildGateCFrames()

	RemoteGuard.On(RemoteNames.BuyWorld, settings.RateLimit, function(worldId: any, ...: any)
		return select("#", ...) == 0 and typeof(worldId) == "string"
	end, tryBuy)
	RemoteGuard.On(RemoteNames.TravelWorld, settings.RateLimit, function(worldId: any, ...: any)
		return select("#", ...) == 0 and typeof(worldId) == "string"
	end, tryTravel)
	Players.PlayerRemoving:Connect(function(player)
		lastTravel[player] = nil
	end)

	PlayerData.ProfileLoaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end

	task.spawn(function()
		while true do
			task.wait(settings.EnforceSeconds)
			SafeTick.Run("Worlds", enforceZones)
		end
	end)
end

return table.freeze(Worlds)
