--!strict
-- Hillside candy-cane stairs + small log lodge (issue #236). Cosmetic client build with
-- ground-snap, hearth, musical piano (existing Config.Sounds only), steaming cider pot
-- (sip emote, no item), and a preset-sticker guestbook synced with LodgeGuestbook.luau.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local LodgeMath = require(ReplicatedStorage.Shared.LodgeMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local CFG = Config.Season.Lodge
local MIX = Config.SoundMix
local Block, Cylinder = BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT = BlobmasParts.UPRIGHT
local SNOW, WHITE, RED, GOLD =
	BlobmasParts.SNOW, BlobmasParts.WHITE, BlobmasParts.RED, BlobmasParts.GOLD
local PINE, PINE_DARK, ORANGE, COAL =
	BlobmasParts.PINE, BlobmasParts.PINE_DARK, BlobmasParts.ORANGE, BlobmasParts.COAL

local LOG = Color3.fromRGB(132, 86, 52)
local LOG_ALT = Color3.fromRGB(112, 72, 44)
local WOOD_DARK = Color3.fromRGB(76, 48, 32)
local FLOOR_COLOR = Color3.fromRGB(156, 110, 72)
local STONE = Color3.fromRGB(122, 118, 126)
local ROOF_COLOR = Color3.fromRGB(142, 54, 52)
local WINDOW = Color3.fromRGB(255, 200, 110)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local SHADOW = Color3.fromRGB(28, 42, 82)
local COPPER = Color3.fromRGB(178, 96, 56)
local CIDER = Color3.fromRGB(214, 128, 42)
local PAPER = Color3.fromRGB(246, 238, 218)

local W, D, H, T = LodgeMath.WIDTH, LodgeMath.DEPTH, LodgeMath.WALL_HEIGHT, LodgeMath.WALL
local HW, HD, F = W / 2, D / 2, LodgeMath.FLOOR
local DOOR_W, DOOR_H = LodgeMath.DOOR_WIDTH, LodgeMath.DOOR_HEIGHT

local HillsideLodge = {}

function HillsideLodge.covers(p: Vector3): boolean
	return LodgeMath.covers(p, CFG)
end

local function makeBox(B: BlobmasParts.Builder, origin: CFrame)
	return function(
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material?,
		solid: boolean?
	): Part
		local p = B.part(Block, size, origin * cf, color, mat)
		p.CanCollide = solid == true
		return p
	end
end

local function makePrompt(parent: Instance, action: string, object: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = action, object
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = CFG.PromptDistance, false
	prompt.Parent = parent
	return prompt
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function attachWorldSound(parent: Instance, soundId: number, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. soundId
	sound.Volume = volume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance, sound.RollOffMaxDistance = MIX.RollOffMin, MIX.RollOffMax
	sound.Parent = parent
	return sound
end

local function buildHillAndStairs(B: BlobmasParts.Builder, base: CFrame, skirt: number)
	local tierCount = #CFG.HillRadii
	local tierH = CFG.HillHeight / tierCount
	for i, radius in CFG.HillRadii do
		local y = (i - 1) * tierH
		local h = tierH + (if i == 1 then skirt else 0)
		local d =
			B.disc(base, y - (if i == 1 then skirt else 0), h, radius * 2, SNOW, Enum.Material.Snow)
		d.CanCollide = true
	end

	-- Flanking mini pines at the foot of the stairs.
	for _, s in { -1, 1 } do
		local at = base * CFrame.new(s * (CFG.StairWidth / 2 + 2.4), 0, CFG.StairStartZ + 0.8)
		B.disc(at, 0, 1.4, 1.0, WOOD_DARK)
		B.disc(at, 1.1, 2.2, 4.4, PINE)
		B.disc(at, 2.9, 1.8, 3.0, PINE_DARK)
		B.bulb(at * CFrame.new(0, 5.0, 0), GOLD, 0.7)
	end

	-- Candy-cane striped steps + sloped striped handrails.
	local box = makeBox(B, base)
	local steps = LodgeMath.stairSteps(CFG)
	for _, step in steps do
		local h = step.rise + (if step.index == 1 then skirt else 0.8)
		local body = box(
			Vector3.new(CFG.StairWidth, h, step.depth + 0.2),
			CFrame.new(0, step.topY - h / 2, step.z),
			if step.isRed then RED else WHITE,
			Enum.Material.SmoothPlastic,
			true
		)
		body.Name = "CandyStep"
	end

	local startPos = Vector3.new(0, 2.6, CFG.StairStartZ)
	local endPos = Vector3.new(0, CFG.HillHeight + 2.6, CFG.StairEndZ)
	local span = endPos - startPos
	local railSegs = 12
	local segLen = span.Magnitude / railSegs
	for _, s in { -1, 1 } do
		local rx = s * (CFG.StairWidth / 2 + 0.25)
		local off = Vector3.new(rx, 0, 0)
		for i = 0, railSegs - 1 do
			local a = startPos:Lerp(endPos, i / railSegs) + off
			local b = startPos:Lerp(endPos, (i + 1) / railSegs) + off
			local seg = B.part(
				Block,
				Vector3.new(0.42, 0.42, segLen + 0.08),
				base * CFrame.lookAt((a + b) / 2, b),
				if i % 2 == 0 then RED else WHITE
			)
			seg.CanCollide = true
		end
		for i = 0, 3 do
			local t = i / 3
			local postBase = Vector3.new(
				rx,
				CFG.HillHeight * t,
				CFG.StairStartZ + (CFG.StairEndZ - CFG.StairStartZ) * t
			)
			B.part(
				Cylinder,
				Vector3.new(3.0, 0.48, 0.48),
				base * CFrame.new(postBase + Vector3.new(0, 1.5, 0)) * UPRIGHT,
				WHITE
			)
			B.part(
				Cylinder,
				Vector3.new(0.7, 0.54, 0.54),
				base * CFrame.new(postBase + Vector3.new(0, 1.5, 0)) * UPRIGHT,
				RED
			)
			if i == 0 or i == 3 then
				local glow =
					B.bulb(base * CFrame.new(postBase + Vector3.new(0, 3.3, 0)), WARM_GLOW, 0.85)
				if i == 0 and s == -1 then
					local light = Instance.new("PointLight")
					light.Color, light.Brightness, light.Range = WARM_GLOW, 1.3, 18
					light.Parent = glow
				end
			end
		end
	end
end

local function buildCabin(B: BlobmasParts.Builder, model: Model, lodgeBase: CFrame)
	local box = makeBox(B, lodgeBase)
	-- Front porch deck linking the top stair (-12.5) to the doorway (-HD = -7).
	box(
		Vector3.new(DOOR_W + 3, 0.4, 5.6),
		CFrame.new(0, 0.2, -HD - 2.8),
		FLOOR_COLOR,
		Enum.Material.WoodPlanks,
		true
	)
	-- Cabin floor and stone trim.
	box(Vector3.new(W + 0.4, F, D + 0.4), CFrame.new(0, F / 2, 0), STONE, Enum.Material.Slate, true)
	box(
		Vector3.new(W - 2 * T, 0.12, D - 2 * T),
		CFrame.new(0, F + 0.06, 0),
		FLOOR_COLOR,
		Enum.Material.WoodPlanks
	)

	-- Log walls (solid core + protruding corner log ends for cabin silhouette).
	box(Vector3.new(W, H, T), CFrame.new(0, F + H / 2, HD - T / 2), LOG, Enum.Material.Wood, true)
	local sideW = (W - DOOR_W) / 2
	for _, s in { -1, 1 } do
		box(
			Vector3.new(T, H, D),
			CFrame.new(s * (HW - T / 2), F + H / 2, 0),
			LOG,
			Enum.Material.Wood,
			true
		)
		box(
			Vector3.new(sideW, H, T),
			CFrame.new(s * (DOOR_W + sideW) / 2, F + H / 2, -HD + T / 2),
			LOG,
			Enum.Material.Wood,
			true
		)
		box(
			Vector3.new(0.55, DOOR_H, T + 0.3),
			CFrame.new(s * (DOOR_W / 2 + 0.28), F + DOOR_H / 2, -HD + T / 2),
			WOOD_DARK
		)
		box(
			Vector3.new(3.2, 2.8, T + 0.2),
			CFrame.new(s * 5.8, F + 4.8, -HD + T / 2),
			WINDOW,
			Enum.Material.Neon
		)
		-- Protruding notched log ends at each corner.
		for _, zSide in { -1, 1 } do
			for row = 0, 5 do
				local ry = F + 0.9 + row * 1.65
				local tone = if row % 2 == 0 then LOG else LOG_ALT
				B.part(
					Cylinder,
					Vector3.new(1.1, 1.0, 1.0),
					lodgeBase * CFrame.new(s * (HW + 0.3), ry, zSide * (HD - 0.5)),
					tone,
					Enum.Material.Wood
				)
			end
		end
	end
	box(
		Vector3.new(DOOR_W, H - DOOR_H, T),
		CFrame.new(0, F + DOOR_H + (H - DOOR_H) / 2, -HD + T / 2),
		LOG,
		Enum.Material.Wood,
		true
	)
	-- Side windows placed clear of piano (left) and guestbook board (right).
	box(
		Vector3.new(T + 0.2, 2.8, 3.2),
		CFrame.new(-HW + T / 2, F + 4.8, -3.8),
		WINDOW,
		Enum.Material.Neon
	)
	box(
		Vector3.new(T + 0.2, 2.8, 3.2),
		CFrame.new(HW - T / 2, F + 4.8, 2.2),
		WINDOW,
		Enum.Material.Neon
	)

	-- Ceiling + warm chandelier light.
	box(Vector3.new(W, 0.45, D), CFrame.new(0, F + H + 0.22, 0), WOOD_DARK, Enum.Material.Wood)
	local ceilingBulb = B.bulb(lodgeBase * CFrame.new(0, F + H - 0.5, -0.5), WINDOW, 0.9)
	local roomLight = Instance.new("PointLight")
	roomLight.Color, roomLight.Brightness, roomLight.Range = WINDOW, 1.5, 22
	roomLight.Parent = ceilingBulb

	-- Gabled snow-capped roof + gable wedges + chimney with smoke.
	local pitch = math.rad(30)
	local top, half = F + H + 0.45, HD + 1.2
	local rise = half * math.tan(pitch)
	local len = half / math.cos(pitch)
	local eave = (half - HD) * math.tan(pitch)
	for _, s in { -1, 1 } do
		local slope = CFrame.new(0, top + rise / 2, s * half / 2) * CFrame.Angles(s * pitch, 0, 0)
		box(Vector3.new(W + 2.4, 0.55, len), slope, ROOF_COLOR, Enum.Material.Wood)
		box(
			Vector3.new(W + 2.4, 0.35, len),
			slope * CFrame.new(0, 0.42, 0),
			SNOW,
			Enum.Material.Snow
		)
		box(
			Vector3.new(T, eave, D),
			CFrame.new(s * (HW - T / 2), top + eave / 2, 0),
			LOG,
			Enum.Material.Wood
		)
		for _, z in { -1, 1 } do
			local wedge = Instance.new("WedgePart")
			wedge.Anchored, wedge.CanCollide, wedge.CanQuery, wedge.CanTouch =
				true, false, false, false
			wedge.Size = Vector3.new(T, rise - eave, HD)
			wedge.CFrame = lodgeBase
				* CFrame.new(s * (HW - T / 2), top + eave + wedge.Size.Y / 2, z * HD / 2)
				* CFrame.Angles(0, if z > 0 then math.pi else 0, 0)
			wedge.Color, wedge.Material = LOG, Enum.Material.Wood
			wedge.Parent = model
		end
	end

	local chimney = box(
		Vector3.new(2.0, 5.2, 2.0),
		CFrame.new(0, top + 3.8, LodgeMath.HEARTH_Z),
		STONE,
		Enum.Material.Brick
	)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Color3.fromRGB(215, 220, 230))
	smoke.Size, smoke.Lifetime = NumberSequence.new(0.8, 2.0), NumberRange.new(2.2, 3.6)
	smoke.Speed, smoke.Rate = NumberRange.new(1.2, 2.2), 3
	smoke.Transparency, smoke.SpreadAngle = NumberSequence.new(0.45, 1), Vector2.new(14, 14)
	smoke.Parent = chimney

	-- Wooden sign over doorway + cozy red rug inside.
	local sign = box(
		Vector3.new(8.5, 1.8, 0.35),
		CFrame.new(0, F + DOOR_H + 1.2, -HD - 0.25),
		WOOD_DARK,
		Enum.Material.Wood
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Parent = Enum.NormalId.Front, 0, sign
	local lbl = Instance.new("TextLabel")
	lbl.Size, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	lbl.Font, lbl.Text, lbl.TextScaled, lbl.TextColor3 =
		Enum.Font.FredokaOne, "Cozy Lodge", true, WARM_GLOW
	lbl.Parent = gui
	box(Vector3.new(7.4, 0.08, 5.2), CFrame.new(0, F + 0.12, 0.6), RED, Enum.Material.Fabric)
end

local function buildHearth(B: BlobmasParts.Builder, lodgeBase: CFrame): (Part, PointLight)
	local box = makeBox(B, lodgeBase)
	local hz = LodgeMath.HEARTH_Z
	box(Vector3.new(5.2, 5.4, 1.6), CFrame.new(0, F + 2.7, hz), STONE, Enum.Material.Brick, true)
	box(Vector3.new(6.0, 0.3, 2.2), CFrame.new(0, F + 0.15, hz - 0.6), STONE, Enum.Material.Slate)
	box(Vector3.new(5.8, 0.4, 2.0), CFrame.new(0, F + 3.5, hz - 0.4), WOOD_DARK, Enum.Material.Wood)
	box(Vector3.new(2.8, 2.2, 0.3), CFrame.new(0, F + 1.3, hz - 0.72), COAL)
	for i, c in { RED, PINE, GOLD } do
		box(
			Vector3.new(0.55, 1.2, 0.25),
			CFrame.new((i - 2) * 1.6, F + 2.6, hz - 1.45),
			c,
			Enum.Material.Fabric
		)
	end
	local fireAnchor =
		box(Vector3.one * 0.6, CFrame.new(0, F + 0.9, hz - 0.9), ORANGE, Enum.Material.Neon)
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = CFG.HearthFireSize, CFG.HearthFireHeat
	fire.Color, fire.SecondaryColor, fire.Parent = WARM_GLOW, ORANGE, fireAnchor
	local embers = Instance.new("ParticleEmitter")
	embers.Rate, embers.Lifetime = CFG.HearthEmberRate, NumberRange.new(1.1, 2.0)
	embers.Speed, embers.SpreadAngle = NumberRange.new(1.8, 3.6), Vector2.new(24, 24)
	embers.LightEmission, embers.Color = 1, ColorSequence.new(WARM_GLOW)
	embers.Size, embers.Transparency = NumberSequence.new(0.18, 0), NumberSequence.new(0, 1)
	embers.Parent = fireAnchor
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness =
		WARM_GLOW, CFG.HearthLightRange, CFG.HearthLightBrightness
	light.Parent = fireAnchor

	-- Fireside log bench matching the two server-created Seats.
	local bh = LodgeMath.BENCH_HEIGHT
	box(
		Vector3.new(5.2, 0.35, 1.6),
		CFrame.new(0, F + bh - 0.18, LodgeMath.BENCH_Z),
		LOG,
		Enum.Material.Wood,
		true
	)
	for _, lx in { -2.1, 2.1 } do
		box(
			Vector3.new(0.45, bh - 0.3, 1.3),
			CFrame.new(lx, F + (bh - 0.3) / 2, LodgeMath.BENCH_Z),
			WOOD_DARK,
			Enum.Material.Wood,
			true
		)
	end
	return fireAnchor, light
end

local function buildPiano(B: BlobmasParts.Builder, lodgeBase: CFrame): RBXScriptConnection
	local box = makeBox(B, lodgeBase)
	local px, pz = LodgeMath.PIANO_X, LodgeMath.PIANO_Z
	local body = box(
		Vector3.new(1.9, 4.4, 5.2),
		CFrame.new(px, F + 2.2, pz),
		WOOD_DARK,
		Enum.Material.Wood,
		true
	)
	box(Vector3.new(0.9, 0.35, 4.8), CFrame.new(px + 1.15, F + 2.45, pz), WHITE)
	for i = -4, 4 do
		if i % 3 ~= 0 then
			box(Vector3.new(0.5, 0.18, 0.24), CFrame.new(px + 0.95, F + 2.68, pz + i * 0.45), COAL)
		end
	end
	box(Vector3.new(0.15, 0.9, 1.6), CFrame.new(px + 0.98, F + 3.4, pz), PAPER)
	-- Piano bench matching server Seat.
	local bh = LodgeMath.BENCH_HEIGHT
	box(
		Vector3.new(1.3, 0.3, 2.6),
		CFrame.new(LodgeMath.PIANO_BENCH_X, F + bh - 0.15, pz),
		WOOD_DARK,
		Enum.Material.Wood,
		true
	)
	for _, lz in { -1.0, 1.0 } do
		box(
			Vector3.new(1.0, bh - 0.3, 0.3),
			CFrame.new(LodgeMath.PIANO_BENCH_X, F + (bh - 0.3) / 2, pz + lz),
			WOOD_DARK,
			Enum.Material.Wood
		)
	end

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Rate, sparkle.LightEmission = 0, 1
	sparkle.Color, sparkle.Size = ColorSequence.new(WARM_GLOW, WHITE), NumberSequence.new(0.35, 0)
	sparkle.Lifetime, sparkle.Speed = NumberRange.new(0.5, 0.9), NumberRange.new(3, 6)
	sparkle.SpreadAngle, sparkle.Parent = Vector2.new(45, 45), body

	local voices = {
		attachWorldSound(body, Config.Sounds.CoinDing.Id, CFG.PianoVolume),
		attachWorldSound(body, Config.Sounds.CoinDing.Id, CFG.PianoVolume),
	}
	local nextVoice, busyUntil = 1, 0
	local promptAnchor = box(Vector3.one, CFrame.new(px + 1.2, F + 3.0, pz), WHITE)
	promptAnchor.Transparency = 1
	local prompt = makePrompt(promptAnchor, "Play jingle", "Lodge Piano")
	return prompt.Triggered:Connect(function()
		local now = os.clock()
		if now < busyUntil then
			return
		end
		busyUntil = now + #CFG.PianoNotes * CFG.PianoStepSeconds + CFG.PianoCooldownSeconds
		prompt.Enabled = false
		task.spawn(function()
			local group = SoundFx.SfxGroup()
			for _, semitone in CFG.PianoNotes do
				if not body.Parent then
					return
				end
				local voice = voices[nextVoice]
				nextVoice = nextVoice % #voices + 1
				if group and voice.SoundGroup ~= group then
					voice.SoundGroup = group
				end
				voice.PlaybackSpeed = LodgeMath.noteSpeed(semitone, CFG.PianoBaseSpeed)
				voice.TimePosition = 0
				voice:Play()
				sparkle:Emit(3)
				task.wait(CFG.PianoStepSeconds)
			end
			task.delay(CFG.PianoCooldownSeconds, function()
				if prompt.Parent then
					prompt.Enabled = true
				end
			end)
		end)
	end)
end

local function buildCider(B: BlobmasParts.Builder, lodgeBase: CFrame): RBXScriptConnection
	local box = makeBox(B, lodgeBase)
	local cx, cz = LodgeMath.CIDER_X, LodgeMath.CIDER_Z
	box(Vector3.new(2.2, 2.5, 4.0), CFrame.new(cx, F + 1.25, cz), LOG, Enum.Material.Wood, true)
	box(Vector3.new(2.5, 0.25, 4.3), CFrame.new(cx, F + 2.62, cz), WOOD_DARK, Enum.Material.Wood)
	B.disc(lodgeBase * CFrame.new(cx, F + 2.75, cz), 0, 1.4, 1.8, COPPER, Enum.Material.Metal)
	local surface =
		B.disc(lodgeBase * CFrame.new(cx, F + 4.1, cz), 0, 0.14, 1.5, CIDER, Enum.Material.Neon)
	for _, dz in { -1.35, 1.35 } do
		B.disc(lodgeBase * CFrame.new(cx - 0.3, F + 2.75, cz + dz), 0, 0.65, 0.52, WHITE)
	end

	local steam = Instance.new("ParticleEmitter")
	steam.Color, steam.Size = ColorSequence.new(WHITE), NumberSequence.new(0.25, 0.85)
	steam.Transparency = NumberSequence.new(0.45, 1)
	steam.Lifetime, steam.Speed = NumberRange.new(1.2, 2.0), NumberRange.new(1.4, 2.6)
	steam.SpreadAngle, steam.Rate, steam.Parent = Vector2.new(18, 18), CFG.CiderSteamRate, surface

	local sipSound = attachWorldSound(surface, Config.Sounds.WishRelease.Id, 0.3)
	local prompt = makePrompt(surface, "Sip warm cider", "Cider Pot")
	local lastSip = -math.huge
	return prompt.Triggered:Connect(function()
		local now = os.clock()
		if now - lastSip < CFG.CiderCooldownSeconds then
			return
		end
		lastSip = now
		steam:Emit(CFG.CiderBurstCount)
		local group = SoundFx.SfxGroup()
		if group and sipSound.SoundGroup ~= group then
			sipSound.SoundGroup = group
		end
		sipSound.PlaybackSpeed, sipSound.TimePosition = 1.05, 0
		sipSound:Play()

		-- Purely cosmetic sip emote above local player's Head (no item/tool granted).
		local char = Players.LocalPlayer.Character
		local head = char and char:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local old = head:FindFirstChild("LodgeCiderEmote")
			if old then
				old:Destroy()
			end
			local bill = Instance.new("BillboardGui")
			bill.Name = "LodgeCiderEmote"
			bill.Size, bill.StudsOffset = UDim2.fromOffset(170, 42), Vector3.new(0, 2.6, 0)
			bill.AlwaysOnTop, bill.Parent = true, head
			local txt = Instance.new("TextLabel")
			txt.Size, txt.BackgroundColor3, txt.BackgroundTransparency =
				UDim2.fromScale(1, 1), SHADOW, 0.2
			txt.Font, txt.Text, txt.TextScaled, txt.TextColor3 =
				Enum.Font.FredokaOne, "*sip* Warm cider!", true, WARM_GLOW
			corner(txt, 10)
			txt.Parent = bill
			local puff = Instance.new("ParticleEmitter")
			puff.Name, puff.Rate, puff.LightEmission = "LodgeCiderPuff", 0, 0.8
			puff.Color, puff.Size = ColorSequence.new(WARM_GLOW, WHITE), NumberSequence.new(0.3, 0)
			puff.Lifetime, puff.Speed = NumberRange.new(0.6, 1.1), NumberRange.new(2, 4)
			puff.SpreadAngle, puff.Parent = Vector2.new(90, 90), head
			puff:Emit(10)
			task.delay(CFG.CiderEmoteSeconds, function()
				if bill.Parent then
					bill:Destroy()
				end
				if puff.Parent then
					puff:Destroy()
				end
			end)
		end
	end)
end

local function makeStickerPicker(): (((number) -> ()) -> (), () -> (), () -> ())
	local screen: ScreenGui? = nil
	local onPick: ((number) -> ())? = nil
	local openToken = 0

	local function close()
		openToken += 1
		if screen then
			screen.Enabled = false
		end
	end

	local function buildGui(): ScreenGui
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled =
			"LodgeStickerPicker", false, true, false
		local backdrop = Instance.new("TextButton")
		backdrop.Size, backdrop.BackgroundColor3, backdrop.BackgroundTransparency =
			UDim2.fromScale(1, 1), SHADOW, 0.55
		backdrop.AutoButtonColor, backdrop.Text = false, ""
		backdrop.Activated:Connect(close)
		backdrop.Parent = gui

		local panel = Instance.new("Frame")
		panel.AnchorPoint, panel.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		panel.Size, panel.BackgroundColor3 = UDim2.fromScale(0.9, 0.55), SHADOW
		corner(panel, 18)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize, limit.Parent = Vector2.new(460, 310), panel
		panel.Parent = backdrop

		local title = Instance.new("TextLabel")
		title.Size, title.BackgroundTransparency = UDim2.fromScale(1, 0.22), 1
		title.Font, title.Text, title.TextScaled, title.TextColor3 =
			Enum.Font.FredokaOne, "Stamp a Guestbook Sticker!", true, WARM_GLOW
		title.Parent = panel

		local gridHolder = Instance.new("Frame")
		gridHolder.Position, gridHolder.Size =
			UDim2.new(0, 12, 0.24, 0), UDim2.new(1, -24, 0.72, -10)
		gridHolder.BackgroundTransparency, gridHolder.Parent = 1, panel
		local grid = Instance.new("UIGridLayout")
		grid.CellSize, grid.CellPadding = UDim2.new(1 / 3, -8, 0.5, -8), UDim2.fromOffset(8, 8)
		grid.Parent = gridHolder

		for index, sticker in CFG.Stickers do
			local btn = Instance.new("TextButton")
			btn.BackgroundColor3, btn.Font = sticker.Color, Enum.Font.FredokaOne
			btn.Text = sticker.Icon .. " " .. sticker.Name
			btn.TextColor3, btn.TextScaled = SHADOW, true
			corner(btn, 14)
			local tc = Instance.new("UITextSizeConstraint")
			tc.MaxTextSize, tc.MinTextSize, tc.Parent = 22, 12, btn
			btn.Activated:Connect(function()
				local cb = onPick
				close()
				if cb then
					cb(index)
				end
			end)
			btn.Parent = gridHolder
		end
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		return gui
	end

	local function open(cb: (number) -> ())
		onPick = cb
		local gui = screen or buildGui()
		screen = gui
		gui.Enabled = true
		openToken += 1
		local mine = openToken
		task.delay(CFG.PickSeconds, function()
			if openToken == mine then
				close()
			end
		end)
	end

	return open,
		close,
		function()
			close()
			if screen then
				screen:Destroy()
				screen = nil
			end
		end
end

local function buildGuestbook(B: BlobmasParts.Builder, lodgeBase: CFrame): () -> ()
	local box = makeBox(B, lodgeBase)
	local gx, gz = LodgeMath.GUESTBOOK_X, LodgeMath.GUESTBOOK_Z
	box(
		Vector3.new(1.5, 3.0, 2.2),
		CFrame.new(gx, F + 1.5, gz),
		WOOD_DARK,
		Enum.Material.Wood,
		true
	)
	box(
		Vector3.new(1.3, 0.22, 1.9),
		CFrame.new(gx - 0.1, F + 3.12, gz) * CFrame.Angles(0, 0, math.rad(14)),
		PAPER
	)
	box(Vector3.new(0.2, 0.25, 1.95), CFrame.new(gx - 0.1, F + 3.16, gz), RED)

	-- Wall-mounted guestbook board showing recent server-shared sticker stamps.
	local board = box(
		Vector3.new(0.3, 4.4, 5.4),
		CFrame.new(HW - T - 0.2, F + 5.6, gz),
		WOOD_DARK,
		Enum.Material.Wood
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence = Enum.NormalId.Left, 0.15
	gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(540, 440)
	gui.Parent = board

	local bg = Instance.new("Frame")
	bg.Size, bg.BackgroundColor3, bg.BorderSizePixel = UDim2.fromScale(1, 1), PAPER, 0
	bg.Parent = gui
	local header = Instance.new("TextLabel")
	header.Size, header.BackgroundColor3 = UDim2.new(1, 0, 0, 56), WOOD_DARK
	header.Font, header.Text, header.TextScaled, header.TextColor3 =
		Enum.Font.FredokaOne, "Lodge Guestbook", true, WARM_GLOW
	header.Parent = bg

	local listFrame = Instance.new("Frame")
	listFrame.Position, listFrame.Size = UDim2.fromOffset(12, 64), UDim2.new(1, -24, 1, -74)
	listFrame.BackgroundTransparency, listFrame.Parent = 1, bg
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding = UDim2.new(0.5, -6, 0, 52), UDim2.fromOffset(8, 6)
	grid.Parent = listFrame

	local function render(entries: any)
		for _, child in listFrame:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local shown = 0
		if typeof(entries) == "table" then
			for i = #entries, 1, -1 do
				local item = entries[i]
				if
					typeof(item) == "table"
					and typeof(item.name) == "string"
					and LodgeMath.validSticker(item.sticker, #CFG.Stickers)
				then
					local st = CFG.Stickers[item.sticker]
					local chip = Instance.new("TextLabel")
					chip.BackgroundColor3, chip.Font = st.Color, Enum.Font.FredokaOne
					chip.TextColor3, chip.TextScaled = SHADOW, true
					chip.Text = string.format("%s %s", st.Icon, item.name)
					corner(chip, 8)
					local tc = Instance.new("UITextSizeConstraint")
					tc.MaxTextSize, tc.MinTextSize, tc.Parent = 22, 12, chip
					chip.Parent = listFrame
					shown += 1
					if shown >= CFG.GuestbookCap then
						break
					end
				end
			end
		end
		if shown == 0 then
			local empty = Instance.new("TextLabel")
			empty.BackgroundTransparency, empty.Font = 1, Enum.Font.FredokaOne
			empty.Text, empty.TextColor3, empty.TextScaled = "Stamp a sticker!", WOOD_DARK, true
			empty.Parent = listFrame
		end
	end

	local anchor =
		B.part(Block, Vector3.one, CFrame.new(LodgeMath.guestbookPosition(lodgeBase)), WHITE)
	anchor.Transparency = 1
	local prompt = makePrompt(anchor, "Stamp guestbook", "Lodge Guestbook")

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local stampRemote = remotes:WaitForChild(RemoteNames.LodgeStamp)
	local syncRemote = remotes:WaitForChild(RemoteNames.LodgeGuestbookSync)
	assert(stampRemote:IsA("RemoteEvent"), "LodgeStamp must be a RemoteEvent")
	assert(syncRemote:IsA("RemoteEvent"), "LodgeGuestbookSync must be a RemoteEvent")

	local openPicker, closePicker, destroyPicker = makeStickerPicker()
	local trigConn = prompt.Triggered:Connect(function()
		openPicker(function(stickerIndex: number)
			stampRemote:FireServer(stickerIndex)
			prompt.Enabled = false
			task.delay(CFG.StampCooldownSeconds, function()
				if prompt.Parent then
					prompt.Enabled = true
				end
			end)
		end)
	end)
	local hideConn = prompt.PromptHidden:Connect(closePicker)
	local syncConn = syncRemote.OnClientEvent:Connect(render)

	-- Hydrate from the server's snapshot attribute for late joiners.
	local initialJson = syncRemote:GetAttribute("StampsJson")
	if typeof(initialJson) == "string" and initialJson ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, initialJson)
		render(if ok then decoded else nil)
	else
		render(nil)
	end

	return function()
		trigConn:Disconnect()
		hideConn:Disconnect()
		syncConn:Disconnect()
		destroyPicker()
	end
end

function HillsideLodge.start(decorFolder: Folder, ground: Instance?)
	if not Config.Season.Christmas then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "HillsideLodge", decorFolder
	local model = Instance.new("Model")
	model.Name, model.Parent = "LogLodge", folder

	local surfaces: { Instance } = { workspace.Terrain }
	if ground then
		table.insert(surfaces, ground)
	end
	local rawBase = LodgeMath.baseCFrame(CFG)
	local baseY, skirt =
		GroundSnap.fit(GroundSnap.sample(LodgeMath.groundSamplePoints(rawBase, CFG), surfaces))
	local base = rawBase + Vector3.new(0, baseY, 0)
	local lodgeBase = LodgeMath.lodgeBase(base, CFG)

	local B = BlobmasParts.makeBuilder(model)
	buildHillAndStairs(B, base, skirt)
	buildCabin(B, model, lodgeBase)
	local fireAnchor, hearthLight = buildHearth(B, lodgeBase)
	local pianoConn = buildPiano(B, lodgeBase)
	local ciderConn = buildCider(B, lodgeBase)
	local cleanupGuestbook = buildGuestbook(B, lodgeBase)

	-- Everything that runs by itself (fire, steam, smoke, lights) pauses when the camera is far away.
	local ambient: { Instance } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Fire") or d:IsA("PointLight") or (d:IsA("ParticleEmitter") and d.Rate > 0) then
			table.insert(ambient, d)
		end
	end

	local clock, hearthActive = 0, true
	local hbConn = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local near = (fireAnchor.Position - cam.CFrame.Position).Magnitude <= CFG.HearthCullDistance
		if near ~= hearthActive then
			hearthActive = near
			for _, d in ambient do
				(d :: any).Enabled = near
			end
		end
		if near then
			local wave = 1
				+ math.sin(clock * 2 * math.pi * CFG.HearthFlickerHz) * CFG.HearthFlickerAmount
			hearthLight.Brightness = CFG.HearthLightBrightness * wave
		end
	end)

	folder.Destroying:Connect(function()
		hbConn:Disconnect()
		pianoConn:Disconnect()
		ciderConn:Disconnect()
		cleanupGuestbook()
	end)
end

return HillsideLodge
