--!strict
-- Village life: footprints in the snow and frosty breath puffs (issue #223). Cosmetic and
-- client only. One throttled Heartbeat loop updates a fixed pool of flat oval prints (oldest
-- reused first) and reuses one ParticleEmitter per nearby character for outdoor breath puffs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local SnowTrailsMath = require(ReplicatedStorage.Shared.SnowTrailsMath)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)

local CFG = Config.Season.Footprints
local PRINT_COLOR = Color3.fromRGB(196, 214, 236) -- slightly darker cool white against snow
local BREATH_COLOR = Color3.fromRGB(240, 248, 255) -- soft frosty white

type PrintSlot = { part: Part, stampedAt: number, active: boolean }
type Track = {
	player: Player,
	character: Model?,
	lastPos: Vector3?,
	carry: number,
	side: number,
	nextBreathAt: number,
	breathAttachment: Attachment?,
	breathEmitter: ParticleEmitter?,
	addedConn: RBXScriptConnection,
	removingConn: RBXScriptConnection,
}

local SnowTrails = {}

local function makeBreath(head: BasePart): (Attachment, ParticleEmitter)
	local att = Instance.new("Attachment")
	att.Name, att.Position = "FrostyBreath", Vector3.new(0, CFG.BreathDown, -CFG.BreathForward)
	att.Parent = head

	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled, emitter.Rate = false, 0
	emitter.Color = ColorSequence.new(BREATH_COLOR)
	emitter.LightEmission, emitter.LightInfluence =
		CFG.BreathLightEmission, CFG.BreathLightInfluence
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, CFG.BreathSizeStart),
		NumberSequenceKeypoint.new(1, CFG.BreathSizeEnd),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(CFG.BreathFadeInShare, CFG.BreathTransparencyStart),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime, emitter.Speed = CFG.BreathLifetime, CFG.BreathSpeed
	emitter.SpreadAngle, emitter.Drag = CFG.BreathSpread, CFG.BreathDrag
	emitter.Acceleration = Vector3.new(0, CFG.BreathRise, 0)
	emitter.RotSpeed, emitter.Rotation = CFG.BreathRotSpeed, CFG.BreathRotation
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Parent = att
	return att, emitter
end

function SnowTrails.start(decorFolder: Folder, ground: Instance?)
	if not Config.Season.Christmas then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "SnowTrails"
	folder.Parent = decorFolder

	-- Pre-allocate the fixed footprint pool (no per-frame Instance.new).
	-- shortcut: PoolCap shared by all walkers, oldest prints recycle early with 3+ walkers nearby; give the local player a reserved share if playtests show it
	local builder = BlobmasParts.makeBuilder(folder)
	local pool: { PrintSlot } = table.create(CFG.PoolCap)
	for i = 1, CFG.PoolCap do
		local p = builder.part(
			BlobmasParts.Ball,
			CFG.Size,
			CFrame.identity,
			PRINT_COLOR,
			Enum.Material.Snow
		)
		p.Name, p.Parent = "Footprint", nil
		pool[i] = { part = p, stampedAt = 0, active = false }
	end
	local cursor = 0

	local localPlayer = Players.LocalPlayer
	local rng = Random.new()
	local tracks: { [Player]: Track } = {}

	-- Footprints stamp on the map ground / Terrain only (matching ChristmasDecor / GroundSnap).
	local map = workspace:FindFirstChild("Map")
	local groundPart = ground or (map and map:FindFirstChild("Ground"))
	local groundSurfaces: { Instance } = { workspace.Terrain }
	if groundPart then
		table.insert(groundSurfaces, groundPart)
	end
	local groundRayParams = RaycastParams.new()
	groundRayParams.FilterType = Enum.RaycastFilterType.Include
	groundRayParams.FilterDescendantsInstances = groundSurfaces
	groundRayParams.IgnoreWater = true

	-- Breath roof check excludes the breathing character so it never hits its own head/accessories.
	local roofRayParams = RaycastParams.new()
	roofRayParams.FilterType = Enum.RaycastFilterType.Exclude
	roofRayParams.IgnoreWater = true
	roofRayParams.RespectCanCollide = true

	local function clearCharacter(track: Track)
		if track.breathAttachment then
			track.breathAttachment:Destroy()
			track.breathAttachment, track.breathEmitter = nil, nil
		end
		track.character, track.lastPos, track.carry = nil, nil, 0
	end

	local function setCharacter(track: Track, character: Model)
		clearCharacter(track)
		track.character = character
		track.nextBreathAt = os.clock() + rng:NextNumber(CFG.BreathMinSeconds, CFG.BreathMaxSeconds)
	end

	local function watchPlayer(player: Player)
		if tracks[player] then
			return
		end
		local track: Track
		track = {
			player = player,
			character = nil,
			lastPos = nil,
			carry = 0,
			side = 1,
			nextBreathAt = 0,
			breathAttachment = nil,
			breathEmitter = nil,
			addedConn = player.CharacterAdded:Connect(function(character)
				setCharacter(track, character)
			end),
			removingConn = player.CharacterRemoving:Connect(function()
				clearCharacter(track)
			end),
		}
		tracks[player] = track
		if player.Character then
			setCharacter(track, player.Character)
		end
	end

	local function unwatchPlayer(player: Player)
		local track = tracks[player]
		if not track then
			return
		end
		track.addedConn:Disconnect()
		track.removingConn:Disconnect()
		tracks[player] = nil
		clearCharacter(track)
	end

	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end

	local playerAddedConn = Players.PlayerAdded:Connect(watchPlayer)
	local playerRemovingConn = Players.PlayerRemoving:Connect(unwatchPlayer)

	local function stampFootprint(hit: RaycastResult, moveDir: Vector3, side: number, now: number)
		cursor = cursor % CFG.PoolCap + 1
		local slot = pool[cursor]
		slot.stampedAt, slot.active = now, true
		slot.part.CFrame = SnowTrailsMath.footprintCFrame(
			hit.Position,
			hit.Normal,
			moveDir,
			side,
			CFG.SideOffset,
			CFG.GroundLift
		)
		slot.part.Transparency = CFG.BaseTransparency
		slot.part.Parent = folder
	end

	local function updateTrack(track: Track, camPos: Vector3, now: number)
		local character = track.character
		if not character or not character.Parent then
			track.lastPos = nil
			return
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not (root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
			track.lastPos = nil
			return
		end
		local rootPos = root.Position
		if (rootPos - camPos).Magnitude > CFG.CullDistance then
			track.lastPos = nil
			return
		end

		local indoors = if track.player == localPlayer
			then track.player:GetAttribute("Indoors") == true
			else VillageHomesLayout.inside(rootPos) ~= nil

		-- Footprints: outdoors, off frozen lake/pond ice, moving horizontally on map ground.
		-- Derived from root displacement + downward ray for every character (local and remote)
		-- because Humanoid.FloorMaterial and Humanoid.MoveDirection do not replicate.
		if indoors or SnowTrailsMath.isOnIce(rootPos) then
			track.lastPos = nil
		else
			local prev = track.lastPos
			if not prev then
				track.lastPos = rootPos
			else
				local move = Vector3.new(rootPos.X - prev.X, 0, rootPos.Z - prev.Z)
				if move.Magnitude >= CFG.MinMoveStuds then
					-- R6 rigs report HipHeight 0; their legs hang below the root instead.
					local legs = if humanoid.RigType == Enum.HumanoidRigType.R6
						then CFG.R6LegStuds
						else 0
					local maxBelow = humanoid.HipHeight + legs + root.Size.Y * 0.5 + CFG.GroundSlack
					local origin = rootPos + Vector3.new(0, CFG.RayUpOffset, 0)
					local hit = workspace:Raycast(
						origin,
						Vector3.new(0, -(CFG.RayUpOffset + maxBelow), 0),
						groundRayParams
					)
					if hit then
						track.lastPos = rootPos
						local shouldStamp, nextCarry, nextSide = SnowTrailsMath.advanceStride(
							track.carry,
							move,
							CFG.StrideStuds,
							track.side
						)
						track.carry, track.side = nextCarry, nextSide
						if shouldStamp then
							stampFootprint(hit, move.Unit, nextSide, now)
						end
					else
						track.lastPos = nil
					end
				end
			end
		end

		-- Frosty breath puffs: reuse one emitter per character's head, outdoors only.
		local headInst = character:FindFirstChild("Head")
		if headInst and headInst:IsA("BasePart") then
			if not track.breathAttachment or track.breathAttachment.Parent ~= headInst then
				if track.breathAttachment then
					track.breathAttachment:Destroy()
				end
				track.breathAttachment, track.breathEmitter = makeBreath(headInst)
			end
			if now >= track.nextBreathAt then
				track.nextBreathAt = now
					+ rng:NextNumber(CFG.BreathMinSeconds, CFG.BreathMaxSeconds)
				if not indoors and track.breathEmitter then
					roofRayParams.FilterDescendantsInstances = { character }
					local roofed = workspace:Raycast(
						headInst.Position,
						Vector3.new(0, CFG.RoofRayStuds, 0),
						roofRayParams
					) ~= nil
					if not roofed then
						track.breathEmitter:Emit(CFG.BreathCount)
					end
				end
			end
		end
	end

	local accum = 0
	local stepSeconds = 1 / CFG.UpdateHz
	local heartbeatConn = RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < stepSeconds then
			return
		end
		accum = 0

		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local camPos, now = camera.CFrame.Position, os.clock()

		for _, track in tracks do
			updateTrack(track, camPos, now)
		end

		for _, slot in pool do
			if slot.active then
				local age = now - slot.stampedAt
				if age >= CFG.FadeSeconds then
					slot.active = false
					slot.part.Parent = nil
				else
					slot.part.Transparency =
						SnowTrailsMath.fadeTransparency(age, CFG.FadeSeconds, CFG.BaseTransparency)
				end
			end
		end
	end)

	-- Clean up connections, breath emitters, and unparented pool parts when decor is destroyed.
	folder.Destroying:Connect(function()
		heartbeatConn:Disconnect()
		playerAddedConn:Disconnect()
		playerRemovingConn:Disconnect()
		for _, track in tracks do
			track.addedConn:Disconnect()
			track.removingConn:Disconnect()
			if track.breathAttachment then
				track.breathAttachment:Destroy()
			end
		end
		table.clear(tracks)
		for _, slot in pool do
			slot.part:Destroy()
		end
	end)
end

return SnowTrails
