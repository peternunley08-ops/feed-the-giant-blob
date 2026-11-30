--!strict
-- The burst half of the Mega POP: confetti, coins, goo, a flash and a shockwave ring.
--
-- Every piece is a pooled Part on this client only. Parts are made on demand up to
-- Config.MegaPop.MaxLivePieces and then reused forever, so a POP never leaks or piles up.
-- One RenderStepped loop moves every live piece with BulkMoveTo (no tween per piece).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)

local SoundFx = require(script.Parent.SoundFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local Settings = Config.MegaPop
local Juice = Config.Dopamine

type Kind = "Confetti" | "Coin" | "Goo" | "Flash" | "Ring"
type Piece = {
	part: Part,
	kind: Kind,
	born: number,
	life: number,
	position: Vector3,
	velocity: Vector3,
	angles: Vector3,
	spin: Vector3,
	gravity: number,
	drag: number,
	floor: number,
	size: Vector3,
	squashAt: number,
	pullDelay: number?,
	pullFrom: Vector3?,
	-- Ring and Flash only: where they grow from and how far.
	center: Vector3,
	angle: number,
	reach: number,
	segments: number,
}

export type Burst = {
	center: Vector3,
	height: number,
	tier: number,
	gooColor: Color3,
	budget: MegaPopMath.Budget,
	vacuum: boolean?,
}

local MegaPopPieces = {}

local HIDDEN = CFrame.new(0, -5000, 0)
local SQUASH_SECONDS = 0.18
local random = Random.new()
local free: { Part } = {}
local live: { Piece } = {}
local made = 0
local folder: Folder? = nil
local started = false
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

local function getFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = "MegaPopFx"
	created.Parent = workspace
	folder = created
	-- Parts in an old folder went with it; start the pool fresh.
	table.clear(free)
	table.clear(live)
	made = 0
	return created
end

local function acquire(): Part?
	local parent = getFolder()
	local part = table.remove(free)
	if part then
		return part
	end
	if made >= Settings.MaxLivePieces then
		return nil
	end
	made += 1
	local created = Instance.new("Part")
	created.Name = "Piece"
	created.Anchored = true
	created.CanCollide = false
	created.CanTouch = false
	created.CanQuery = false
	created.CastShadow = false
	created.Transparency = 1
	created.CFrame = HIDDEN
	created.Parent = parent
	return created
end

local function release(piece: Piece)
	local part = piece.part
	part.Transparency = 1
	part.CFrame = HIDDEN
	table.insert(free, part)
end

local function spawnPiece(
	kind: Kind,
	position: Vector3,
	velocity: Vector3,
	life: number,
	size: Vector3,
	color: Color3
): Piece?
	if #live >= Settings.MaxLivePieces then
		return nil
	end
	local part = acquire()
	if not part then
		return nil
	end
	part.Shape = if kind == "Goo" or kind == "Flash"
		then Enum.PartType.Ball
		elseif kind == "Coin" then Enum.PartType.Cylinder
		else Enum.PartType.Block
	part.Material = if kind == "Goo" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	part.Reflectance = if kind == "Goo" then 0.15 else 0
	part.Color = color
	part.Size = size
	part.Transparency = 0
	local piece: Piece = {
		part = part,
		kind = kind,
		born = os.clock(),
		life = life,
		position = position,
		velocity = velocity,
		angles = Vector3.new(
			random:NextNumber(0, 6),
			random:NextNumber(0, 6),
			random:NextNumber(0, 6)
		),
		spin = Vector3.new(
			random:NextNumber(-9, 9),
			random:NextNumber(-9, 9),
			random:NextNumber(-9, 9)
		),
		gravity = 0,
		drag = 0,
		floor = -math.huge,
		size = size,
		squashAt = -math.huge,
		center = position,
		angle = 0,
		reach = 0,
		segments = 1,
	}
	table.insert(live, piece)
	return piece
end

-- A random direction around the blob, mostly sideways, with an upward kick.
local function fountain(speed: NumberRange, spread: number, grow: number): Vector3
	local angle = random:NextNumber(0, 2 * math.pi)
	local out = random:NextNumber(0.25, 1) * spread * grow
	return Vector3.new(
		math.cos(angle) * out,
		random:NextNumber(speed.Min, speed.Max) * grow,
		math.sin(angle) * out
	)
end

local function lifeOf(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function burstCount(count: number): number
	if count > 0 and PopImpact.ReducedMotion() then
		return math.max(1, math.floor(count * 0.25))
	end
	return count
end

local function emitConfetti(burst: Burst, scale: number, grow: number, floor: number)
	local palette = MegaPopMath.Palette(burst.tier)
	for _ = 1, burstCount(burst.budget.Confetti) do
		local piece = spawnPiece(
			"Confetti",
			burst.center + Vector3.yAxis * burst.height * 0.25,
			fountain(Settings.ConfettiSpeed, Settings.ConfettiSpread, grow),
			lifeOf(Settings.ConfettiLife),
			Settings.ConfettiSize * scale,
			palette[random:NextInteger(1, #palette)]
		)
		if piece then
			piece.gravity = Settings.ConfettiGravity
			piece.drag = Settings.ConfettiDrag
			piece.floor = floor
		end
	end
end

local function emitCoins(burst: Burst, scale: number, grow: number, floor: number)
	for index = 1, burst.budget.Coins do
		local launch = if burst.vacuum then Juice.CoinLaunch else 1
		local piece = spawnPiece(
			"Coin",
			burst.center + Vector3.yAxis * burst.height * 0.3,
			fountain(Settings.CoinSpeed, Settings.CoinSpread, grow) * launch,
			lifeOf(Settings.CoinLife),
			Settings.CoinSize * scale,
			Settings.CoinColor
		)
		if piece then
			piece.gravity = Settings.CoinGravity
			if burst.vacuum then
				local delay = Juice.CoinBounceSeconds
					+ (index - 1) / burst.budget.Coins * Juice.CoinStagger
				piece.gravity *= Juice.CoinGravityScale * grow
				piece.pullDelay = delay
				piece.life = delay + Juice.CoinFlight
			end
			piece.floor = floor + piece.size.Y / 2
		end
	end
end

local function emitGoo(burst: Burst, scale: number, grow: number, floor: number)
	for _ = 1, burst.budget.Goo do
		local diameter = random:NextNumber(Settings.GooSize.Min, Settings.GooSize.Max) * scale
		local piece = spawnPiece(
			"Goo",
			burst.center,
			fountain(Settings.GooSpeed, Settings.GooSpread, grow),
			lifeOf(Settings.GooLife),
			Vector3.one * diameter,
			burst.gooColor
		)
		if piece then
			piece.gravity = Settings.GooGravity
			piece.floor = floor + diameter / 2
		end
	end
end

local function emitRing(burst: Burst, floor: number)
	local segments = burst.budget.Ring
	local base = Vector3.new(burst.center.X, floor + 0.3, burst.center.Z)
	for index = 1, segments do
		local piece = spawnPiece(
			"Ring",
			base,
			Vector3.zero,
			Settings.RingSeconds,
			Vector3.one,
			Settings.RingColor
		)
		if piece then
			piece.angle = (index - 1) / segments * 2 * math.pi
			piece.reach = burst.height * Settings.RingRadius
			piece.segments = segments
		end
	end
end

local function emitFlash(burst: Burst)
	if PopImpact.ReducedMotion() then
		return
	end
	for _ = 1, burst.budget.Flash do
		local piece = spawnPiece(
			"Flash",
			burst.center,
			Vector3.zero,
			Settings.FlashSeconds,
			Vector3.one * burst.height * 0.9,
			Settings.FlashColor
		)
		if piece then
			piece.reach = burst.height * 1.6
		end
	end
end

-- Starts one burst. Pieces past the live cap are skipped, never queued.
function MegaPopPieces.Burst(burst: Burst)
	local sizeScale = MegaPopMath.SizeScale(burst.height)
	local scale = sizeScale * (1 + (MegaPopMath.TierBoost(burst.tier) - 1) * 0.4)
	local grow = math.sqrt(sizeScale)
	local floor = burst.center.Y - burst.height / 2
	emitFlash(burst)
	emitRing(burst, floor)
	emitGoo(burst, scale, grow, floor)
	emitCoins(burst, scale, grow, floor)
	emitConfetti(burst, scale, grow, floor)
end

local function stepFalling(piece: Piece, dt: number)
	local velocity = piece.velocity
	if piece.drag > 0 then
		velocity *= math.exp(-piece.drag * dt)
	end
	velocity -= Vector3.yAxis * piece.gravity * dt
	local position = piece.position + velocity * dt
	if position.Y < piece.floor then
		position = Vector3.new(position.X, piece.floor, position.Z)
		if piece.pullDelay then
			velocity = Vector3.new(velocity.X, -velocity.Y * Juice.CoinBounce, velocity.Z)
		elseif piece.kind == "Goo" and velocity.Y < -4 then
			velocity =
				Vector3.new(velocity.X * 0.7, -velocity.Y * Settings.GooBounce, velocity.Z * 0.7)
			piece.squashAt = os.clock()
		else
			velocity = Vector3.new(velocity.X * 0.5, 0, velocity.Z * 0.5)
			piece.spin *= 0.9
		end
	end
	piece.velocity = velocity
	piece.position = position
	piece.angles += piece.spin * dt
end

local function ringFrame(piece: Piece, part: Part, alpha: number): CFrame
	local eased = 1 - (1 - alpha) ^ 3
	local radius = math.max(0.5, piece.reach * eased)
	local thickness = Settings.RingThickness * (1 - alpha * 0.6) * math.max(1, piece.reach / 12)
	local length = 2 * math.pi * radius / piece.segments * 0.92
	part.Size = Vector3.new(thickness, thickness * 0.5, length)
	part.Transparency = alpha
	local out = Vector3.new(math.cos(piece.angle), 0, math.sin(piece.angle))
	local spot = piece.center + out * radius
	return CFrame.lookAt(spot, spot + Vector3.new(-out.Z, 0, out.X))
end

local function frameOf(piece: Piece, age: number, now: number): CFrame
	local part = piece.part
	local alpha = math.clamp(age / piece.life, 0, 1)
	if piece.kind == "Ring" then
		return ringFrame(piece, part, alpha)
	elseif piece.kind == "Flash" then
		part.Size = piece.size:Lerp(Vector3.one * piece.reach, 1 - (1 - alpha) ^ 2)
		part.Transparency = 0.15 + 0.85 * alpha
		return CFrame.new(piece.center)
	end
	part.Transparency = if piece.pullFrom then 0 else MegaPopMath.Fade(age, piece.life)
	if piece.kind == "Goo" then
		-- Squash flat for a moment after each bounce.
		local squash = 1 - math.clamp((now - piece.squashAt) / SQUASH_SECONDS, 0, 1)
		local flat = 1 - 0.45 * squash
		local wide = 1 / math.sqrt(flat)
		part.Size = Vector3.new(piece.size.X * wide, piece.size.Y * flat, piece.size.Z * wide)
		return CFrame.new(piece.position)
	end
	local angles = piece.angles
	return CFrame.new(piece.position) * CFrame.Angles(angles.X, angles.Y, angles.Z)
end

local lastDing = -math.huge

local function step(dt: number)
	if #live == 0 then
		return
	end
	local now = os.clock()
	local character = if Config.Dopamine.Enabled then Players.LocalPlayer.Character else nil
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local destination = if root and root:IsA("BasePart") then root.Position else nil
	table.clear(moveParts)
	table.clear(moveFrames)
	local index = 1
	while index <= #live do
		local piece = live[index]
		local age = now - piece.born
		if age >= piece.life or not piece.part.Parent then
			if piece.part.Parent then
				local delay = piece.pullDelay
				if
					delay
					and piece.pullFrom
					and destination
					and now - lastDing >= Juice.DingInterval
				then
					lastDing = now
					local note = 1
						+ math.floor((delay - Juice.CoinBounceSeconds) / Juice.DingInterval)
					SoundFx.CoinDing(note)
				end
				release(piece)
			end
			-- Swap-remove: O(1) per finished piece.
			live[index] = live[#live]
			live[#live] = nil
		else
			local delay = piece.pullDelay
			if delay and age >= delay and destination then
				local from = piece.pullFrom or piece.position
				piece.pullFrom = from
				local t = math.clamp((age - delay) / Juice.CoinFlight, 0, 1)
				piece.position = from:Lerp(destination, t * t)
					+ Vector3.yAxis * (Juice.CoinArc * math.sin(t * math.pi))
				piece.angles += piece.spin * dt
			elseif piece.kind ~= "Ring" and piece.kind ~= "Flash" then
				stepFalling(piece, dt)
			end
			table.insert(moveParts, piece.part)
			table.insert(moveFrames, frameOf(piece, age, now))
			index += 1
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function MegaPopPieces.Init()
	if started then
		return
	end
	started = true
	RunService.RenderStepped:Connect(step)
end

return table.freeze(MegaPopPieces)
