--!strict
-- Makes every blob look alive: breathing, blinking, eyes that follow food,
-- chomps, springy growth, a fullness tremble and a tier-up celebration.
--
-- The server owns the real blob parts and sets their Size and CFrame. This
-- module never touches those. It hides the real parts on this client only
-- (LocalTransparencyModifier) and animates a local copy in their place.
--
-- BlobLife.WindUp holds a blob at its full size for the Mega POP wind-up (it swells,
-- trembles and flashes white) and plays the shrink and tier-up sweep only afterwards.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobRigView = require(script.Parent.BlobRigView)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local Pressure = require(script.Parent.Dopamine.Pressure)
local Juice = Config.Dopamine
local Settings = Config.BlobLife
local PopSettings = Config.MegaPop

type Kind = "Body" | "Belly" | "Eye" | "Pupil" | "Mouth" | "Other"
type Piece = {
	source: BasePart,
	visual: Part,
	kind: Kind,
	offset: Vector3,
	rotation: CFrame,
	eye: Vector3,
	size: Vector3,
	transparency: number,
}
type Rig = {
	model: Model,
	owner: Player,
	visual: Model,
	skin: BlobRigView.View?,
	body: BasePart,
	mouth: Part,
	mouthOffset: Vector3,
	pieces: { Piece },
	parts: { BasePart },
	frames: { CFrame },
	glow: Highlight,
	glowPhase: number,
	sweat: ParticleEmitter?,
	crumbs: ParticleEmitter,
	sparkles: ParticleEmitter,
	ring: { Part }?,
	ringActive: boolean,
	hiddenHighlight: Highlight?,
	tier: number?,
	scale: number,
	velocity: number,
	targetScale: number,
	templateHeight: number,
	phase: number,
	blinkAt: number,
	biteAt: number,
	gulpAt: number,
	gulpRipple: Vector3,
	gulpCarry: Vector3,
	gulpSquash: number,
	gulpSquashCarry: number,
	tierAt: number,
	shownColor: Color3,
	fromColor: Color3,
	colorAt: number,
	visible: boolean,
	flights: { [BasePart]: number },
	idleFor: number, -- seconds since a far blob was last drawn
	-- Mega POP wind-up
	windUpStart: number,
	windUpEnd: number,
	windUpScale: number,
	windUpColor: Color3,
	windingUp: boolean,
	windUpTierUp: boolean,
	dropScale: number,
	droppedAt: number,
}

local BlobLife = {}
local random = Random.new()
local rigs: { [Model]: Rig } = {}
local tau = 2 * math.pi

local kinds: { [string]: Kind } = {
	Body = "Body",
	Belly = "Belly",
	EyeLeft = "Eye",
	EyeRight = "Eye",
	PupilLeft = "Pupil",
	PupilRight = "Pupil",
	-- Eye shines ride on their pupils; the mouth outline and tongue ride on the mouth.
	ShineLeft = "Pupil",
	ShineRight = "Pupil",
	Mouth = "Mouth",
	MouthRim = "Mouth",
	Tongue = "Mouth",
}
local pupilEyes: { [string]: string } = {
	PupilLeft = "EyeLeft",
	PupilRight = "EyeRight",
	ShineLeft = "EyeLeft",
	ShineRight = "EyeRight",
}

local function cosmetic(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

local function wave(now: number, frequency: number, phase: number): number
	return math.sin(now * frequency + phase)
end

local function nextBlink(now: number): number
	return now + random:NextNumber(Settings.BlinkInterval.Min, Settings.BlinkInterval.Max)
end

local function particles(parent: Part, direction: Enum.NormalId, spread: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.SpreadAngle = Vector2.one * spread
	emitter.EmissionDirection = direction
	emitter.LightEmission = Settings.ParticleLight
	emitter.Parent = parent
	return emitter
end

local function emit(
	emitter: ParticleEmitter,
	count: number,
	scale: number,
	lifetime: NumberRange,
	speed: NumberRange,
	size: number
)
	emitter.Lifetime = lifetime
	emitter.Speed = NumberRange.new(speed.Min * scale, speed.Max * scale)
	emitter.Size = NumberSequence.new(size * scale, 0)
	emitter:Emit(count)
end

-- A Ball part always keeps a uniform size, so squash and stretch would not
-- show. The copy is a Block with a sphere mesh, which stretches freely.
local function copyOf(original: Part): Part
	local copy = original:Clone()
	copy:ClearAllChildren()
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	cosmetic(copy)
	-- A part already rounded by a sphere mesh (the tongue) keeps that round look.
	local sphereMesh = original:FindFirstChildOfClass("SpecialMesh")
	if
		original.Shape == Enum.PartType.Ball
		or (sphereMesh and sphereMesh.MeshType == Enum.MeshType.Sphere)
	then
		copy.Shape = Enum.PartType.Block
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = copy
	end
	return copy
end

local function buildPieces(model: Model, template: Model, shape: Model): { Piece }?
	local pivot = template:GetPivot()
	local pieces: { Piece } = {}
	local centres: { [string]: Vector3 } = {}
	for _, original in template:GetChildren() do
		if original:IsA("Part") then
			local source = model:FindFirstChild(original.Name)
			if not source or not source:IsA("BasePart") then
				return nil
			end
			local offset = pivot:ToObjectSpace(original.CFrame)
			local copy = copyOf(original)
			local kind: Kind = kinds[original.Name] or "Other"
			copy.Parent = shape
			centres[original.Name] = offset.Position
			table.insert(pieces, {
				source = source,
				visual = copy,
				kind = kind,
				offset = offset.Position,
				rotation = offset.Rotation,
				eye = offset.Position,
				size = original.Size,
				transparency = source.LocalTransparencyModifier,
			})
		end
	end
	for _, piece in pieces do
		local eyeName = pupilEyes[piece.visual.Name]
		local eyeCentre = if eyeName then centres[eyeName] else nil
		if eyeCentre then
			piece.eye = eyeCentre
		end
	end
	return pieces
end

local function buildRing(parent: Model): { Part }
	local ring: { Part } = {}
	for _ = 1, Settings.RingSegments do
		local segment = Instance.new("Part")
		cosmetic(segment)
		segment.CastShadow = false
		segment.Material = Enum.Material.Neon
		segment.Transparency = 1
		segment.Parent = parent
		table.insert(ring, segment)
	end
	return ring
end

local function findPiece(pieces: { Piece }, name: string): Piece?
	for _, piece in pieces do
		if piece.visual.Name == name then
			return piece
		end
	end
	return nil
end

local function build(model: Model, template: Model, owner: Player, now: number): Rig?
	local body = model:FindFirstChild("Body")
	local templateBody = template:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") or not templateBody or not templateBody:IsA("Part") then
		return nil
	end
	local visual = Instance.new("Model")
	visual.Name = "BlobLife"
	local shape = Instance.new("Model")
	shape.Name = "Shape"
	shape.Parent = visual
	local pieces = buildPieces(model, template, shape)
	local mouth = pieces and findPiece(pieces, "Mouth")
	local visualBody = pieces and findPiece(pieces, "Body")
	if not pieces or not mouth or not visualBody then
		visual:Destroy()
		return nil
	end

	local glow = Instance.new("Highlight")
	-- AlwaysOnTop draws one outer silhouette. Occluded drew jagged seams where the face pieces
	-- meet the breathing body (owner photo, Dec 2).
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	-- The whole shape, so the ready-to-POP glow traces the outer edge, not the belly seam.
	glow.Adornee = shape
	glow.Enabled = false
	glow.Parent = visual
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	for index, piece in pieces do
		parts[index] = piece.visual
		frames[index] = CFrame.identity
	end
	local scale = body.Size.Y / templateBody.Size.Y
	return {
		model = model,
		owner = owner,
		visual = visual,
		skin = if owner == Players.LocalPlayer
			then BlobRigView.new(model, visual, glow, templateBody.Size.Y)
			else nil,
		body = body,
		mouth = mouth.visual,
		mouthOffset = mouth.offset,
		pieces = pieces,
		parts = parts,
		frames = frames,
		glow = glow,
		glowPhase = 0,
		sweat = if Juice.Enabled then Pressure.Sweat(visualBody.visual) else nil,
		-- The face points along the blob's local +Z, which is the Back face.
		crumbs = particles(mouth.visual, Enum.NormalId.Back, Settings.CrumbSpread),
		sparkles = particles(visualBody.visual, Enum.NormalId.Top, Settings.SparkleSpread),
		ring = nil,
		ringActive = false,
		hiddenHighlight = nil,
		tier = nil,
		scale = scale,
		velocity = 0,
		targetScale = scale,
		templateHeight = templateBody.Size.Y,
		phase = random:NextNumber(0, tau),
		blinkAt = nextBlink(now),
		biteAt = -math.huge,
		gulpAt = -math.huge,
		gulpRipple = Vector3.zero,
		gulpCarry = Vector3.zero,
		gulpSquash = 0,
		gulpSquashCarry = 0,
		tierAt = -math.huge,
		shownColor = body.Color,
		fromColor = body.Color,
		colorAt = -math.huge,
		visible = false,
		flights = {},
		idleFor = 0,
		windUpStart = -math.huge,
		windUpEnd = -math.huge,
		windUpScale = scale,
		windUpColor = body.Color,
		windingUp = false,
		windUpTierUp = false,
		dropScale = scale,
		droppedAt = -math.huge,
	}
end

local function restoreHighlight(rig: Rig)
	local highlight = rig.hiddenHighlight
	if highlight and highlight.Parent then
		highlight.Enabled = true
	end
	rig.hiddenHighlight = nil
end

local function setVisible(rig: Rig, visible: boolean)
	if rig.visible == visible then
		return
	end
	rig.visible = visible
	if not visible and rig.skin then
		rig.skin.pause()
	end
	rig.visual.Parent = if visible then workspace else nil
	for _, piece in rig.pieces do
		piece.source.LocalTransparencyModifier = if visible then 1 else piece.transparency
	end
	if not visible then
		restoreHighlight(rig)
		rig.crumbs:Clear()
		rig.sparkles:Clear()
		if rig.sweat then
			rig.sweat.Enabled = false
			rig.sweat:Clear()
		end
	end
end

local function destroy(model: Model, rig: Rig)
	setVisible(rig, false)
	if rig.skin then
		rig.skin.destroy()
	end
	rig.visual:Destroy()
	rigs[model] = nil
end

-- Sphere-vs-frustum test in camera space. The camera looks down its -Z, so
-- depth is -Z. A side plane through the camera tilted by the half angle keeps
-- a sphere when |x| <= depth * tan + radius / cos, and 1 / cos = sqrt(1 + tan^2).
-- No division by depth, so spheres beside or behind the camera stay correct.
local function canSee(camera: Camera, body: BasePart): boolean
	local radius = body.Size.Magnitude / 2
	local centre = camera.CFrame:PointToObjectSpace(body.Position)
	local distance = centre.Magnitude
	if distance <= radius then
		return true
	end
	if distance > Settings.ViewDistance + radius then
		return false
	end
	local depth = -centre.Z
	if depth + radius < -camera.NearPlaneZ then
		return false
	end
	local viewport = camera.ViewportSize
	local tanY = math.tan(math.rad(camera.FieldOfView / 2))
	local tanX = tanY * viewport.X / math.max(viewport.Y, 1)
	local maxY = depth * tanY + radius * math.sqrt(1 + tanY * tanY)
	local maxX = depth * tanX + radius * math.sqrt(1 + tanX * tanX)
	return math.abs(centre.X) <= maxX and math.abs(centre.Y) <= maxY
end

-- Closed-form underdamped spring, stable across frame rates and repeated feeds.
local function updateScale(rig: Rig, dt: number)
	local decay = Settings.GrowthDecay
	local frequency = Settings.GrowthFrequency
	local offset = rig.scale - rig.targetScale
	local swing = (rig.velocity + decay * offset) / frequency
	local sine, cosine = math.sin(frequency * dt), math.cos(frequency * dt)
	local envelope = math.exp(-decay * dt)
	local displacement = envelope * (offset * cosine + swing * sine)
	rig.velocity = envelope * frequency * (swing * cosine - offset * sine) - decay * displacement
	rig.scale = math.max(rig.targetScale * Settings.MinGrowthRatio, rig.targetScale + displacement)
end

local function bodyPose(
	rig: Rig,
	now: number,
	fullness: number,
	spring: number,
	bounce: number
): (CFrame, Vector3)
	local inhale = wave(now, Settings.BreathFrequency, rig.phase)
	local sway = wave(now, Settings.WobbleFrequency, rig.phase)
	local tremble = fullness * Settings.TremorAngle
	local roll = wave(now, Settings.TremorFrequency, rig.phase) * tremble
	local pitch = wave(now, Settings.TremorJitterFrequency, rig.phase * 2) * tremble
	local vertical = inhale * Settings.BreathHeight
		- spring * Settings.BiteSquash
		+ bounce * Settings.TierStretch
	local squeeze = Vector3.new(1 - vertical / 2, 1 + vertical, 1 - vertical / 2) * rig.scale
	local pose = rig.model:GetPivot()
		* CFrame.new(0, bounce * Settings.TierLift * rig.scale, 0)
		* CFrame.Angles(pitch, 0, sway * Settings.WobbleAngle + roll + spring * Settings.BiteWobble)
	return pose, squeeze
end

-- Returns where the pupils look and how close the nearest food is (0 to 1).
local function gazeAt(rig: Rig, pose: CFrame, squeeze: Vector3, now: number): (Vector3, number)
	local drift = Settings.PupilDriftFrequency
	local gaze = Vector3.new(
		wave(now, drift, rig.phase),
		wave(now, drift * 0.7, rig.phase * 1.3),
		0
	) * Settings.PupilDrift
	local open = 0
	-- Placed from this frame's pose: the mouth part has not moved yet.
	local mouth = pose:PointToWorldSpace(rig.mouthOffset * squeeze)
	for food, progress in rig.flights do
		if food.Parent and progress >= open then
			open = progress
			local direction = pose:VectorToObjectSpace(food.Position - mouth)
			local planar = Vector3.new(direction.X, direction.Y, 0)
			gaze = planar
				/ math.max(planar.Magnitude, Settings.GazeSoftness * rig.scale)
				* Settings.PupilTrack
		end
	end
	return gaze, open * open * (3 - 2 * open)
end

-- Returns the eye height and the mouth stretch for the current mood.
local function expression(
	rig: Rig,
	now: number,
	fullness: number,
	open: number,
	spring: number,
	celebrating: boolean
): (number, Vector3)
	if now >= rig.blinkAt + Settings.BlinkDuration then
		rig.blinkAt = nextBlink(now)
	end
	local blink = math.clamp((now - rig.blinkAt) / Settings.BlinkDuration, 0, 1)
	local eyes = 1 - math.sin(blink * math.pi) * Settings.BlinkDepth
	-- Priority: tier-up party, then the bite snap, then incoming food, then
	-- the lingering smile. Each chomp snaps shut even while more food flies in.
	local sinceBite = now - rig.biteAt
	local satisfied = sinceBite < Settings.SatisfiedDuration
	if celebrating then
		return eyes * Settings.SatisfiedEyes,
			Settings.Smile:Lerp(Settings.ClosedBite, math.max(0, spring))
	elseif sinceBite < Settings.BiteCloseDuration then
		return eyes * Settings.SatisfiedEyes, Settings.ClosedBite
	elseif open > 0 then
		local wideEyes = eyes * (1 + open * Settings.AnticipateEyes)
		local openMouth =
			Vector3.new(1 + open * Settings.OpenWidth, 1 + open * Settings.OpenHeight, 1)
		if not satisfied then
			return wideEyes, openMouth
		end
		-- Reopen from the bite instead of snapping; the happy squint eases out slower.
		local afterBite = sinceBite - Settings.BiteCloseDuration
		local mouthBack = math.clamp(afterBite / Settings.ReopenDuration, 0, 1)
		local eyesBack =
			math.clamp(afterBite / (Settings.SatisfiedDuration - Settings.BiteCloseDuration), 0, 1)
		local squint = eyes * Settings.SatisfiedEyes
		return squint + (wideEyes - squint) * eyesBack,
			Settings.ClosedBite:Lerp(openMouth, mouthBack)
	elseif satisfied then
		return eyes * Settings.SatisfiedEyes,
			Settings.Smile:Lerp(Settings.ClosedBite, math.max(0, spring))
	end
	return eyes * (1 + fullness * Settings.FullEyes),
		Vector3.new(
			1 - fullness * Settings.FullMouthWidth,
			Settings.IdleMouthHeight + fullness * Settings.FullMouthHeight,
			1
		)
end

-- The server swaps the body color at once on tier-up; ease it over instead.
local function bodyColors(rig: Rig, now: number): (Color3, number)
	local color = rig.body.Color
	if color ~= rig.shownColor then
		rig.fromColor = rig.shownColor
		rig.shownColor = color
		rig.colorAt = now
	end
	local progress = math.clamp((now - rig.colorAt) / Settings.TierDuration, 0, 1)
	local flash = math.sin(progress * math.pi) * Settings.SweepFlash
	local delayed = math.clamp((progress - Settings.BellyDelay) / (1 - Settings.BellyDelay), 0, 1)
	local base = rig.fromColor:Lerp(color, progress)
	return base:Lerp(Settings.SweepColor, flash), math.sin(delayed * math.pi) * Settings.SweepFlash
end

local function placePieces(
	rig: Rig,
	now: number,
	pose: CFrame,
	squeeze: Vector3,
	eyes: number,
	gaze: Vector3,
	mouth: Vector3
)
	local bodyColor, bellyFlash = bodyColors(rig, now)
	local belly, cheeks, eyeRipple = rig.gulpRipple.X, rig.gulpRipple.Y, rig.gulpRipple.Z
	for index, piece in rig.pieces do
		local part = piece.visual
		local kind = piece.kind
		local offset = piece.offset
		local stretch = Vector3.one
		local color = piece.source.Color
		if kind == "Body" then
			color = bodyColor
		elseif kind == "Belly" then
			color = color:Lerp(Settings.SweepColor, bellyFlash)
			stretch = Vector3.new(1 + belly, 1 + belly, 1 + belly)
			offset += Vector3.new(0, -piece.size.Y * belly / 4, offset.Z * belly / 2)
		elseif kind == "Eye" then
			stretch = Vector3.new(1, eyes, 1)
		elseif kind == "Pupil" then
			-- Pupils squash toward the eye's centre so they stay inside a blink.
			local fromEye = offset - piece.eye
			stretch = Vector3.new(1, eyes, 1)
			offset = piece.eye
				+ Vector3.new(fromEye.X + gaze.X, (fromEye.Y + gaze.Y) * eyes, fromEye.Z)
			part.Transparency = 1 - math.clamp(eyes / Settings.PupilFadeHeight, 0, 1)
		elseif kind == "Mouth" then
			stretch = mouth
			offset = rig.mouthOffset + (offset - rig.mouthOffset) * mouth
			-- The mouth, rim and tongue form the cheek region on this template.
			offset += Vector3.new(0, rig.templateHeight * cheeks, rig.mouthOffset.Z * cheeks)
		end
		if kind == "Eye" or kind == "Pupil" then
			offset += Vector3.yAxis * (rig.templateHeight * eyeRipple)
		end
		part.Color = color
		part.Size = piece.size * squeeze * stretch
		rig.frames[index] = pose * CFrame.new(offset * squeeze) * piece.rotation
	end
	workspace:BulkMoveTo(rig.parts, rig.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function updateGlow(rig: Rig, fullness: number, bounce: number)
	local found = rig.model:FindFirstChild("TierHighlight")
	local tierHighlight = if found and found:IsA("Highlight") then found else nil
	local outlined = tierHighlight ~= nil
	if tierHighlight then
		-- The server outline would trace the hidden parts, so this glow redraws it.
		if tierHighlight.Enabled then
			tierHighlight.Enabled = false
		end
		rig.hiddenHighlight = tierHighlight
	else
		rig.hiddenHighlight = nil
	end
	local pulse = (math.sin(rig.glowPhase + rig.phase) + 1) / 2
	local intensity = math.max(fullness * pulse, bounce)
	rig.glow.Enabled = intensity > 0 or outlined
	if rig.glow.Enabled then
		rig.glow.FillColor = Settings.GlowColor
		rig.glow.FillTransparency = 1 - intensity * Settings.GlowFill
		rig.glow.OutlineColor = rig.body.Color:Lerp(Settings.GlowColor, intensity)
		rig.glow.OutlineTransparency = if outlined then 0 else 1 - intensity
	end
end

local function updateRing(rig: Rig, tier: number)
	local ring = rig.ring
	if tier >= 1 then
		if ring and rig.ringActive then
			rig.ringActive = false
			for _, segment in ring do
				segment.Transparency = 1
			end
		end
		return
	end
	if not ring then
		ring = buildRing(rig.visual)
		rig.ring = ring
	end
	rig.ringActive = true
	local pivot = rig.model:GetPivot()
	local eased = 1 - (1 - tier) ^ 3
	local radius = (Settings.RingStart + eased * Settings.RingTravel) * rig.scale
	local length = tau * radius / #ring * Settings.RingCoverage
	local thickness = Settings.RingThickness * rig.scale
	local lift = Vector3.yAxis * Settings.RingHeight * rig.scale
	local color = rig.body.Color:Lerp(Settings.SweepColor, 1 - tier)
	for index, segment in ring do
		local angle = index / #ring * tau
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		segment.Size = Vector3.new(thickness, thickness, length)
		segment.CFrame = pivot * CFrame.new(radial * radius + lift) * CFrame.Angles(0, -angle, 0)
		segment.Color = color
		segment.Transparency = tier
	end
end

local function gulpWave(progress: number): number
	if progress <= 0 or progress >= 1 then
		return 0
	end
	return math.sin(progress * tau * Settings.GulpCycles)
		* math.exp(-Settings.GulpDecay * progress)
		* (1 - progress)
end

if RunService:IsStudio() then
	assert(
		gulpWave(0) == 0 and math.abs(gulpWave(0.99)) < 0.01 and gulpWave(1) == 0,
		"Gulp must start and settle at neutral"
	)
	for sample = 1, 99 do
		assert(math.abs(gulpWave(sample / 100)) <= 1, "Gulp wave exceeded its amplitude bound")
	end
end

local function render(rig: Rig, now: number, fullness: number, flash: Color3?)
	local elapsed = now - rig.gulpAt
	-- The bite squash stays under Reduced Motion, as before; only the gulp blend and ripple are gated.
	local bite = math.clamp(elapsed / Settings.BiteDuration, 0, 1)
	local spring = math.sin(bite * tau * Settings.BiteCycles) * (1 - bite)
	rig.gulpRipple = Vector3.zero
	if elapsed < Settings.GulpDuration and not PopImpact.ReducedMotion() then
		local carry = 1 - math.clamp(elapsed / Settings.GulpBlendDuration, 0, 1)
		spring = rig.gulpSquashCarry * carry + spring * (1 - carry)
		local progress = (elapsed - Settings.BiteCloseDuration)
			/ (Settings.GulpDuration - Settings.BiteCloseDuration)
		local delay = Settings.GulpRippleDelay
		rig.gulpRipple = rig.gulpCarry:Lerp(
			Vector3.new(
				gulpWave(progress),
				gulpWave((progress - delay) / (1 - delay)),
				gulpWave((progress - 2 * delay) / (1 - 2 * delay))
			) * Settings.GulpBulge,
			1 - carry
		)
	end
	rig.gulpSquash = spring
	local tier = math.clamp((now - rig.tierAt) / Settings.TierDuration, 0, 1)
	local bounce = if tier < 1 then math.sin(tier * math.pi) else 0
	local pose, squeeze = bodyPose(rig, now, fullness, spring, bounce)
	local gaze, open = gazeAt(rig, pose, squeeze, now)
	local eyes, mouth = expression(rig, now, fullness, open, spring, tier < 1)
	placePieces(rig, now, pose, squeeze, eyes, gaze, mouth)
	if rig.skin and rig.visible then
		rig.skin.render(pose, rig.scale, flash)
	end
	updateGlow(rig, fullness, bounce)
	updateRing(rig, tier)
end

local function fillRatioOf(owner: Player): number
	local mass = owner:GetAttribute("Mass")
	local popMass = owner:GetAttribute("PopMass")
	if typeof(mass) ~= "number" or typeof(popMass) ~= "number" or popMass <= 0 then
		return 0
	end
	return math.clamp(mass / popMass, 0, 1)
end

-- Reads the server's size and tier. Returns true when the blob just tiered up.
local function track(rig: Rig, now: number): boolean
	local targetScale = rig.body.Size.Y / rig.templateHeight
	if targetScale < rig.targetScale then
		-- The POP effect covers the reset to the next tier's starting size. Remember the
		-- size it had, in case the wind-up starts a frame after the server's reset arrives.
		rig.dropScale = rig.scale
		rig.droppedAt = now
		rig.scale = targetScale
		rig.velocity = 0
	end
	rig.targetScale = targetScale
	local tier = rig.owner:GetAttribute("Tier")
	if typeof(tier) ~= "number" then
		return false
	end
	local tierUp = rig.tier ~= nil and tier > rig.tier
	rig.tier = tier
	if tierUp then
		rig.tierAt = now
	end
	return tierUp
end

-- Seconds around a POP in which a size drop, tier-up or color change belongs to it.
local POP_WINDOW = 0.5

-- Swell, tremble and flash white; the sweep and the tier bounce wait until it ends.
local function windUp(rig: Rig, now: number)
	local alpha = math.clamp((now - rig.windUpStart) / (rig.windUpEnd - rig.windUpStart), 0, 1)
	local eased = alpha * alpha
	rig.scale = rig.windUpScale * (1 + PopSettings.WindUpInflate * eased)
	rig.velocity = 0
	if rig.tierAt >= rig.windUpStart - POP_WINDOW then
		rig.tierAt = rig.windUpEnd
	end
	local flash = rig.windUpColor:Lerp(PopSettings.FlashColor, PopSettings.WindUpFlash * eased)
	render(rig, now, 1 + (PopSettings.WindUpTremor - 1) * alpha, flash)
	if rig.colorAt >= rig.windUpStart - POP_WINDOW then
		rig.colorAt = rig.windUpEnd
	end
	for _, piece in rig.pieces do
		if piece.kind == "Body" or piece.kind == "Belly" then
			piece.visual.Color = flash
		end
	end
end

local function step(model: Model, rig: Rig, now: number, dt: number, camera: Camera?)
	if
		rig.owner.Parent ~= Players
		or not model:IsDescendantOf(workspace)
		or rig.body.Parent ~= model
	then
		destroy(model, rig)
		return
	end
	local tierUp = track(rig, now)
	if rig.windingUp and tierUp then
		-- Hold the tier-up sparkles until the burst.
		rig.windUpTierUp = true
		tierUp = false
	end
	if not camera or not canSee(camera, rig.body) then
		setVisible(rig, false)
		rig.scale = rig.targetScale
		rig.velocity = 0
		rig.windingUp = false
		rig.windUpTierUp = false
		rig.windUpEnd = -math.huge
		-- Off screen the color is already current; no late flash when seen again.
		rig.shownColor = rig.body.Color
		rig.fromColor = rig.body.Color
		rig.colorAt = -math.huge
		return
	end
	local ratio = fillRatioOf(rig.owner)
	local tension = Pressure.Amount(ratio)
	local glowHz = Juice.PressureGlowHz
	local speed = if tension
		then tau * (glowHz.Min + (glowHz.Max - glowHz.Min) * tension)
		else Settings.GlowPulseFrequency
	rig.glowPhase = (rig.glowPhase + speed * dt) % tau

	local hold = if Juice.Enabled then Juice.HitStop else 0
	local sweat = rig.sweat
	if sweat then
		local spraying = tension ~= nil and now >= rig.windUpEnd + hold
		sweat.Enabled = spraying
		if spraying and tension then
			local range = Juice.SweatRate
			sweat.Rate = range.Min + (range.Max - range.Min) * tension
		end
	end
	if now < rig.windUpEnd + hold then
		rig.windingUp = true
		if now < rig.windUpEnd or now - dt < rig.windUpEnd then
			windUp(rig, math.min(now, rig.windUpEnd))
		end
		setVisible(rig, true)
		return
	elseif rig.windingUp then
		-- Burst: snap to the new size and let the spring settle from there.
		rig.windingUp = false
		rig.scale = rig.targetScale
		rig.velocity = 0
		tierUp = tierUp or rig.windUpTierUp
		rig.windUpTierUp = false
	end
	updateScale(rig, dt)
	local fullness =
		math.clamp((ratio - Settings.FullnessStarts) / (1 - Settings.FullnessStarts), 0, 1)
	render(rig, now, fullness)
	setVisible(rig, true)
	if tierUp then
		if rig.skin then
			rig.skin.play("TierUp")
		end
		rig.sparkles.Color = ColorSequence.new(Settings.SweepColor, rig.body.Color)
		emit(
			rig.sparkles,
			Settings.SparkleCount,
			rig.scale,
			Settings.SparkleLifetime,
			Settings.SparkleSpeed,
			Settings.SparkleSize
		)
	end
end

local function scan(now: number)
	local map = workspace:FindFirstChild("Map")
	local templates = map and map:FindFirstChild("Templates")
	local template = templates and templates:FindFirstChild("BlobTemplate")
	if not map or not template or not template:IsA("Model") then
		return
	end
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		if blob and blob:IsA("Model") and plot:IsDescendantOf(map) and not rigs[blob] then
			local userId = blob:GetAttribute("OwnerUserId")
			local owner = if typeof(userId) == "number"
				then Players:GetPlayerByUserId(userId)
				else nil
			if owner then
				rigs[blob] = build(blob, template, owner, now)
			end
		end
	end
end

-- Another player's blob across the map is a few pixels tall, so it can skip frames. Its springs
-- are closed-form, so one long step lands in the same place. Bites, flights and POPs never skip.
local function canSkip(rig: Rig, now: number, camera: Camera?): boolean
	return camera ~= nil
		and rig.owner ~= Players.LocalPlayer
		and not rig.windingUp
		and now >= rig.windUpEnd
		and now - rig.biteAt >= Settings.GulpDuration
		and now - rig.tierAt >= Settings.TierDuration
		and next(rig.flights) == nil
		and rig.idleFor < 1 / Config.BlobLod.FarHz
		and (camera.CFrame.Position - rig.body.Position).Magnitude
			> Config.BlobLod.NearStuds + rig.body.Size.X / 2
end

-- Starts the Mega POP wind-up on this blob. Safe to call for any blob, seen or not.
function BlobLife.WindUp(model: Model, seconds: number)
	local rig = rigs[model]
	if not rig or seconds <= 0 then
		return
	end
	local now = os.clock()
	local justDropped = now - rig.droppedAt < POP_WINDOW
	local recolored = now - rig.colorAt < POP_WINDOW
	rig.windingUp = true
	rig.windUpStart = now
	rig.windUpEnd = now + seconds
	rig.windUpScale = if justDropped then math.max(rig.dropScale, rig.scale) else rig.scale
	rig.windUpColor = if recolored then rig.fromColor else rig.shownColor
	if rig.skin then
		rig.skin.play("MegaPop", seconds)
	end
end

function BlobLife.Flight(model: Model, food: BasePart, progress: number)
	local rig = rigs[model]
	if rig then
		rig.flights[food] = progress
	end
end

function BlobLife.MouthPosition(model: Model, fallback: BasePart): Vector3
	local rig = rigs[model]
	return if rig and rig.visible then rig.mouth.Position else fallback.Position
end

function BlobLife.Land(model: Model, food: BasePart, arrived: boolean)
	local rig = rigs[model]
	if not rig then
		return
	end
	rig.flights[food] = nil
	if not arrived then
		return
	end
	rig.biteAt = os.clock()
	rig.gulpAt = rig.biteAt
	rig.gulpCarry = rig.gulpRipple
	rig.gulpSquashCarry = rig.gulpSquash
	if rig.visible then
		if rig.skin and not rig.windingUp then
			rig.skin.play("Gulp")
		end
		rig.crumbs.Color = ColorSequence.new(food.Color)
		emit(
			rig.crumbs,
			Settings.CrumbCount,
			rig.scale,
			Settings.CrumbLifetime,
			Settings.CrumbSpeed,
			Settings.CrumbSize
		)
	end
end

local started = false

function BlobLife.Init()
	if started then
		return
	end
	started = true
	local nextScan = 0
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		if now >= nextScan then
			nextScan = now + Settings.ScanInterval
			scan(now)
		end
		local camera = workspace.CurrentCamera
		for model, rig in rigs do
			rig.idleFor += dt
			if not canSkip(rig, now, camera) then
				step(model, rig, now, rig.idleFor, camera)
				rig.idleFor = 0
			end
		end
	end)
end

return table.freeze(BlobLife)
