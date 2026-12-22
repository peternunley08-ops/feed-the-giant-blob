--!strict
-- Equipped Blob Babies of every player (#244, #360): orbit the owner's blob while the owner
-- stands right at it, otherwise trail in an arc behind the owner on a Beam leash, hopping
-- while the owner walks. Cosmetic and client-only. BabyFx builds the
-- pet parts and calls dress() once per part, step() every frame and forget() when a player leaves.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BabyAnims = require(ReplicatedStorage.Shared.BabyAnims)
local Config = require(ReplicatedStorage.Shared.Config)
local LeashMath = require(ReplicatedStorage.Shared.LeashMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local RigAnimator = require(script.Parent.RigAnimator)

type Look = {
	SizeScale: number,
	GlowBrightness: number,
	ParticleRate: number,
	LeashColor: Color3,
}
type Fx = ParticleEmitter | PointLight | Trail
type PetState = {
	pos: Vector3?,
	dir: Vector3,
	acc: number, -- seconds since this pet last moved (only matters for far pets)
	beam: Beam,
	fx: { Fx },
	baseSize: Vector3,
	move: string, -- signature move from BabySpecies (#361)
	playAt: number?, -- os.clock() when the move started, nil = not playing
}

local pileMotion = Config.SnackPiles
local looks = Config.LeashLooks :: { [string]: Look }
-- Weak keys: a destroyed pet part drops its state without any bookkeeping.
local states = setmetatable({}, { __mode = "k" }) :: { [Part]: PetState }
local anchors: { [Player]: Attachment } = {}
local atHome: { [Player]: boolean } = {}
local stoppedAt: { [Player]: number } = {} -- when the owner last stood still, for the idle hop
local nextShow: { [Player]: number } = {} -- when one of this player's pets next plays its move

-- Both leash ends point their curve axis down so the leash sags instead of arching up.
local DROOP = Vector3.new(0, 0, -90)
local ANCHOR_OFFSET = Vector3.new(0, 0, 0.6) -- back of the avatar's root
local BOB_PHASE = 1.7
local MIN_HEADING_SQ = 1e-4

local LeashPets = {}

-- Adds the rarity tells (size, glow, sparkles) and the leash beam to a pet part.
function LeashPets.dress(baby: Part, rarity: string?, move: string?)
	local look = looks[rarity or ""] or looks.Common
	baby.Size *= look.SizeScale

	local fx: { Fx } = {}
	local trail = baby:FindFirstChildOfClass("Trail") -- Legendary rainbow trail from BabyFx
	if trail then
		table.insert(fx, trail)
	end
	if look.GlowBrightness > 0 then
		local light = Instance.new("PointLight")
		light.Color = baby.Color
		light.Brightness = look.GlowBrightness
		light.Range = Config.LeashGlowRange
		light.Shadows = false
		light.Parent = baby
		table.insert(fx, light)
	end
	if look.ParticleRate > 0 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(look.LeashColor)
		sparkles.Rate = look.ParticleRate
		sparkles.Lifetime = NumberRange.new(0.6, 1)
		sparkles.Speed = NumberRange.new(1, 2)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.LightEmission = 0.6
		sparkles.Parent = baby
		table.insert(fx, sparkles)
	end

	local petEnd = Instance.new("Attachment")
	petEnd.Orientation = DROOP
	petEnd.Parent = baby
	local beam = Instance.new("Beam")
	beam.Attachment1 = petEnd
	beam.Color = ColorSequence.new(look.LeashColor)
	beam.Width0 = Config.LeashBeamWidth
	beam.Width1 = Config.LeashBeamWidth
	beam.CurveSize0 = Config.LeashBeamCurve
	beam.CurveSize1 = -Config.LeashBeamCurve
	beam.FaceCamera = true
	beam.LightEmission = 0.3
	beam.Enabled = false
	beam.Parent = baby

	states[baby] = {
		pos = nil,
		dir = Vector3.zAxis,
		acc = 0,
		beam = beam,
		fx = fx,
		baseSize = baby.Size,
		move = move or "",
	}
	LeashPets.play(baby) -- a new pet part = just equipped (or hatched into an empty slot)
end

-- Starts the pet's signature move. Reduced Motion players never see it.
function LeashPets.play(baby: Part, delivered: boolean?)
	local state = states[baby]
	if state and not PopImpact.ReducedMotion() then
		state.playAt = os.clock()
		if delivered and RigAnimator.enabled() then
			for _, effect in state.fx do
				if effect:IsA("ParticleEmitter") and effect.Enabled then
					effect:Emit(math.ceil(effect.Rate * Config.Animations.FadeSeconds))
				end
			end
		end
	end
end

function LeashPets.forget(player: Player)
	local anchor = anchors[player]
	if anchor then
		anchor:Destroy()
	end
	anchors[player] = nil
	atHome[player] = nil
	stoppedAt[player] = nil
	nextShow[player] = nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- One leash start per avatar, shared by all of that player's pets. A respawn builds a new root,
-- so the old anchor (destroyed with the old character) is replaced here.
local function anchorFor(player: Player, root: BasePart): Attachment
	local anchor = anchors[player]
	if anchor and anchor.Parent == root then
		return anchor
	end
	if anchor then
		anchor:Destroy()
	end
	local fresh = Instance.new("Attachment")
	fresh.Name = "LeashAnchor"
	fresh.Position = ANCHOR_OFFSET
	fresh.Orientation = DROOP
	fresh.Parent = root
	anchors[player] = fresh
	return fresh
end

local function setShown(state: PetState, beamOn: boolean, fxOn: boolean)
	if state.beam.Enabled ~= beamOn then
		state.beam.Enabled = beamOn
	end
	for _, inst in state.fx do
		if inst.Enabled ~= fxOn then
			inst.Enabled = fxOn
		end
	end
end

-- `glide` false places the pet on the target (orbit keeps the old exact hop). `lift` is added
-- after smoothing so the hop stays crisp instead of being flattened by the glide.
local function movePet(
	baby: Part,
	state: PetState,
	target: Vector3,
	elapsed: number,
	glide: boolean,
	lift: number,
	face: Vector3?,
	pose: BabyAnims.Pose?
)
	local from = state.pos
	local nextPos = target
	if
		glide
		and from
		and not LeashMath.shouldSnap((target - from).Magnitude, Config.LeashSnapDistance)
	then
		nextPos = from:Lerp(target, LeashMath.smoothAlpha(Config.LeashSmoothing, elapsed))
		local dx, dz = nextPos.X - from.X, nextPos.Z - from.Z
		if dx * dx + dz * dz > MIN_HEADING_SQ then
			state.dir = Vector3.new(dx, 0, dz).Unit
		end
	end
	if face then
		local toward = Vector3.new(face.X - nextPos.X, 0, face.Z - nextPos.Z)
		if toward.Magnitude > MIN_HEADING_SQ then
			state.dir = toward.Unit
		end
	end
	state.pos = nextPos
	local shown = nextPos + Vector3.new(0, lift + (if pose then pose.Lift else 0), 0)
	baby.CFrame = CFrame.lookAt(shown, shown + state.dir)
	if pose then
		baby.CFrame *= CFrame.Angles(pose.Pitch, pose.Yaw, pose.Roll)
	end
end

-- Call once per frame for every player's pets.
function LeashPets.step(dt: number, visuals: { [Player]: { Part } }, bodies: { [Player]: BasePart })
	local now = os.clock()
	local bounce = visuals[Players.LocalPlayer] ~= nil and RigAnimator.enabled()
	local camera = workspace.CurrentCamera
	local cameraPos = if camera then camera.CFrame.Position else nil
	for player, babies in visuals do
		local body = bodies[player]
		if not body then
			continue
		end
		local root = rootOf(player)
		local pile = player:GetAttribute("SnackPileTarget")
		local targetPile = if typeof(pile) == "Vector3" then pile else nil
		local home = root == nil
			or LeashMath.shouldOrbit(
				root.Position,
				body.Position,
				math.max(body.Size.X, body.Size.Z) / 2,
				Config.LeashOrbitNearStuds,
				atHome[player] == true,
				Config.LeashOrbitHysteresisStuds
			)
		atHome[player] = home
		local anchor = if root and not home and not targetPile then anchorFor(player, root) else nil
		-- Idle (#361): owner stopped for LeashIdleFaceSeconds = pets face them and hop.
		local ownerSpeed = 0
		if root then
			local velocity = root.AssemblyLinearVelocity
			ownerSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		end
		if ownerSpeed > Config.LeashHopMinSpeed then
			stoppedAt[player] = nil
		elseif not stoppedAt[player] then
			stoppedAt[player] = now
		end
		local idle = now - (stoppedAt[player] or now) >= Config.LeashIdleFaceSeconds
		-- Every BabyAnimEverySeconds one random pet of this player plays its signature move.
		if now >= (nextShow[player] or now + Config.BabyAnimEverySeconds) and #babies > 0 then
			LeashPets.play(babies[math.random(#babies)])
		end
		if not nextShow[player] or now >= nextShow[player] then
			nextShow[player] = now + Config.BabyAnimEverySeconds
		end

		local count = #babies
		for index, baby in babies do
			local state = states[baby]
			if not state then
				continue
			end
			if state.beam.Attachment0 ~= anchor then
				state.beam.Attachment0 = anchor
			end
			local current = state.pos
			local far = player ~= Players.LocalPlayer
				and cameraPos ~= nil
				and current ~= nil
				and LeashMath.isFar((current - cameraPos).Magnitude, Config.LeashMaxVisibleStuds)
			local leashOn = player:GetAttribute("LeashOff") ~= true
			setShown(state, anchor ~= nil and leashOn and not far, not far)
			-- FoodFx reads this to skip throw visuals while the pet is out walking.
			local leashed = anchor ~= nil or targetPile ~= nil
			if baby:GetAttribute("Leashed") ~= leashed then
				baby:SetAttribute("Leashed", leashed)
			end

			state.acc += dt
			if far and not LeashMath.rateDue(state.acc, Config.LeashFarUpdateHz) then
				continue
			end
			local elapsed = state.acc
			state.acc = 0

			local target: Vector3
			local lift = 0
			local face: Vector3? = nil
			local following = root ~= nil and not home
			local attackTarget = LeashMath.pileTarget(
				targetPile,
				index,
				count,
				pileMotion.AttackRadius,
				pileMotion.AttackOffsetY
			)
			if attackTarget then
				target = attackTarget
				face = targetPile
				following = true
				if not PopImpact.ReducedMotion() then
					lift = math.abs(math.sin(now * pileMotion.AttackHopSpeed + index))
						* pileMotion.AttackHopHeight
				end
			elseif root and following then
				target = LeashMath.followTarget(
					root.Position,
					root.CFrame.LookVector,
					index,
					count,
					Config.LeashFollowDistance,
					Config.LeashArcStepDegrees,
					Config.LeashFloatOffset
				)
				lift = LeashMath.lift(
					now,
					index * BOB_PHASE,
					if idle then math.huge else ownerSpeed,
					Config.LeashHopMinSpeed,
					Config.LeashHopHeight,
					if idle then Config.LeashIdleHopSpeed else Config.LeashHopSpeed,
					Config.LeashBobHeight,
					Config.LeashBobSpeed
				)
				face = if idle then root.Position else nil
			else
				target = body.Position + LeashMath.orbitOffset(now, index, count, body.Size)
			end
			local pose: BabyAnims.Pose? = nil
			local playAt = state.playAt
			local size = state.baseSize
			if playAt then
				local t = (now - playAt) / Config.BabyAnimSeconds
				if t >= 1 or far then
					state.playAt = nil
				else
					pose = BabyAnims.pose(state.move, t)
					size *= Vector3.new(pose.Wide, pose.Tall, pose.Wide)
				end
			end
			-- Squash at contact and keep the feet planted. The original part carries
			-- the species markings, outfit, trail, and tap target through every hop.
			if bounce and player == Players.LocalPlayer and not far then
				local hop = if pose and state.move == "Hop"
					then pose.Lift
					elseif
						not pose
						and following
						and (idle or ownerSpeed > Config.LeashHopMinSpeed)
					then lift
					else nil
				if hop then
					local contact = 1 - math.clamp(hop / Config.LeashHopHeight, 0, 1)
					local height = 1 - 0.14 * contact ^ 3
					local width = 1 / math.sqrt(height)
					lift -= size.Y * (1 - height) / 2
					size *= Vector3.new(width, height, width)
				end
			end
			if baby.Size ~= size then
				baby.Size = size
			end
			movePet(baby, state, target, elapsed, following, lift, face, pose)
		end
	end
end

return LeashPets
