--!strict
-- Cozy client-only props & local interactions inside the Coffee, Bakery and Sweets village
-- shops (issue #231). Cosmetic only; never hands out items.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local VillageShopsMath = require(ReplicatedStorage.Shared.VillageShopsMath)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local S = Config.Season.Shops
local F = VillageHomesLayout.FLOOR
local v3, cf = Vector3.new, CFrame.new
local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local WHITE, SNOW, RED, GOLD =
	BlobmasParts.WHITE, BlobmasParts.SNOW, BlobmasParts.RED, BlobmasParts.GOLD
local GINGER, COAL, PINE, BULBS =
	BlobmasParts.GINGER, BlobmasParts.COAL, BlobmasParts.PINE, BlobmasParts.BULBS
local Glass, Metal, Fabric, Neon, Snow =
	Enum.Material.Glass,
	Enum.Material.Metal,
	Enum.Material.Fabric,
	Enum.Material.Neon,
	Enum.Material.Snow

local COOL_SHADOW = Color3.fromRGB(28, 42, 82)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local WOOD, WOOD_DARK = Color3.fromRGB(120, 82, 52), Color3.fromRGB(82, 54, 36)
local PINK_SOFT, HEART_PINK = Color3.fromRGB(255, 165, 190), Color3.fromRGB(255, 105, 150)
local COFFEE_TABLES = {
	Vector2.new(-6.5, -4),
	Vector2.new(6.5, 0.5),
	Vector2.new(-6.5, 0.5),
	Vector2.new(6.5, -4),
}
local WHEEL_DISC_ROT = CFrame.Angles(0, math.rad(90), 0)

type ShopState = {
	center: Vector3,
	lights: { PointLight },
	emitters: { ParticleEmitter },
	active: boolean,
}
type Heart = { att: Attachment, gui: BillboardGui, label: TextLabel }
type CatAnim = {
	shop: ShopState,
	body: Part,
	baseSize: Vector3,
	baseCf: CFrame,
	hearts: { Heart },
	startAt: number,
	active: boolean,
}
type RegisterAnim = {
	shop: ShopState,
	drawer: Part,
	closedCf: CFrame,
	startAt: number,
	active: boolean,
}
type WheelPart = { part: Part, offset: CFrame }
type WheelAnim = {
	shop: ShopState,
	center: CFrame,
	disc: Part?,
	parts: { WheelPart },
	click: Sound,
	baseAngle: number,
	startAt: number,
	lastNotch: number,
	active: boolean,
}
type Ctx = {
	conns: { RBXScriptConnection },
	sounds: { Sound },
	shops: { ShopState },
	cats: { CatAnim },
	registers: { RegisterAnim },
	wheels: { WheelAnim },
	lightCount: number,
	grouped: boolean,
}

local VillageShops = {}

local function nearCamera(pos: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and VillageShopsMath.withinDistance(cam.CFrame.Position, pos, S.CullDistance)
end

local function playSound(sound: Sound, speed: number?)
	if not sound.SoundGroup then
		local group = SoundFx.SfxGroup()
		if not group then
			return
		end
		sound.SoundGroup = group
	end
	if speed then
		sound.PlaybackSpeed = speed
	end
	sound.TimePosition = 0
	sound:Play()
end

local function makeSound(parent: Instance, id: number, vol: number, spd: number, ctx: Ctx): Sound
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed = "rbxassetid://" .. id, vol, spd
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = S.RollOff.Min, S.RollOff.Max
	local group = SoundFx.SfxGroup()
	if group then
		s.SoundGroup = group
	else
		ctx.grouped = false
	end
	s.Parent = parent
	table.insert(ctx.sounds, s)
	return s
end

local function makeSparkle(parent: Instance, colors: ColorSequence, size: number): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Color, pe.LightEmission, pe.Rate = colors, 1, 0
	pe.Lifetime, pe.Speed = NumberRange.new(0.45, 0.85), NumberRange.new(4, 9)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Parent = parent
	return pe
end

local function addLight(parent: Instance, range: number, bright: number, shop: ShopState, ctx: Ctx)
	if ctx.lightCount >= S.MaxLights then
		return
	end
	ctx.lightCount += 1
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = WARM_GLOW, range, bright
	light.Parent = parent
	table.insert(shop.lights, light)
end

local function addPrompt(
	B: BlobmasParts.Builder,
	pos: CFrame,
	action: string,
	obj: string,
	shop: ShopState,
	ctx: Ctx,
	onTrigger: () -> ()
)
	local anchor = B.part(Block, Vector3.one, pos, WHITE)
	anchor.Transparency = 1
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText = action, obj
	p.MaxActivationDistance, p.RequiresLineOfSight = S.PromptDistance, false
	p.Parent = anchor
	local nextAt = 0
	table.insert(
		ctx.conns,
		p.Triggered:Connect(function()
			local now = os.clock()
			if now < nextAt or not nearCamera(shop.center) then
				return
			end
			nextAt = now + S.PromptCooldown
			onTrigger()
		end)
	)
end

local function buildCoffee(B: BlobmasParts.Builder, base: CFrame, shop: ShopState, ctx: Ctx)
	local function at(x: number, y: number, z: number): CFrame
		return base * cf(x, y, z)
	end

	-- Sleepy white cat curled on a plaid cushion near the left tables.
	local c = S.CoffeeCatSpot
	local cush = at(c.X, F + 0.3, c.Z)
	B.part(Ball, v3(2.3, 0.42, 2.3), cush, RED, Fabric)
	for _, off in { -0.45, 0.45 } do
		B.part(Block, v3(1.85, 0.06, 0.22), cush * cf(0, 0.19, off), PINE, Fabric)
		B.part(Block, v3(0.18, 0.07, 1.85), cush * cf(off, 0.2, 0), GOLD, Fabric)
	end
	local catCf, bodySize = at(c.X, F + 0.78, c.Z), v3(1.45, 0.74, 1.12)
	local body = B.part(Ball, bodySize, catCf, WHITE)
	local head = catCf * cf(-0.55, 0.22, -0.25)
	B.part(Ball, v3(0.7, 0.6, 0.65), head, WHITE)
	for _, s in { -1, 1 } do
		local earCf = head * cf(s * 0.2, 0.32, 0.02) * CFrame.Angles(0, 0, math.rad(s * -16))
		B.part(Block, v3(0.18, 0.26, 0.12), earCf, WHITE)
		B.part(Block, v3(0.14, 0.04, 0.05), head * cf(s * 0.13, 0.04, -0.32), COAL)
	end
	B.part(Ball, Vector3.one * 0.1, head * cf(0, -0.04, -0.33), PINK_SOFT)
	B.part(Ball, v3(0.7, 0.26, 0.26), catCf * cf(0.35, -0.14, -0.52), WHITE)
	B.part(Ball, v3(0.45, 0.24, 0.26), catCf * cf(0.68, -0.12, -0.22), WHITE)

	local hAnchor = B.part(Block, Vector3.one * 0.2, catCf * cf(0, 0.55, 0), WHITE)
	hAnchor.Transparency = 1
	local hearts: { Heart } = {}
	for _ = 1, S.CatHeartCount do
		local att = Instance.new("Attachment")
		att.Parent = hAnchor
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.LightInfluence, gui.MaxDistance, gui.Enabled =
			UDim2.fromScale(0.7, 0.7), 0, S.CullDistance, false
		gui.Parent = att
		local lbl = Instance.new("TextLabel")
		lbl.Size, lbl.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		lbl.Text, lbl.Font, lbl.TextScaled = "♥", Enum.Font.FredokaOne, true
		lbl.TextColor3, lbl.TextStrokeColor3 = HEART_PINK, COOL_SHADOW
		lbl.Parent = gui
		table.insert(hearts, { att = att, gui = gui, label = lbl })
	end
	local purr = makeSound(hAnchor, S.CatPurrSoundId, S.CatPurrVolume, S.CatPurrSpeed, ctx)
	local anim: CatAnim = {
		shop = shop,
		body = body,
		baseSize = bodySize,
		baseCf = catCf,
		hearts = hearts,
		startAt = 0,
		active = false,
	}
	table.insert(ctx.cats, anim)
	local p = c + S.CoffeeCatPromptOffset
	addPrompt(B, at(p.X, F + p.Y, p.Z), "Pet", "Shop Cat", shop, ctx, function()
		anim.startAt, anim.active = os.clock(), true
		playSound(purr)
	end)

	-- Tabletop lanterns (capped lights on first CoffeeLanternLightCap tables) & cookie plates.
	local lanternLights = 0
	for _, t in COFFEE_TABLES do
		local lx, lz = t.X - 0.65, t.Y - 0.2
		B.disc(at(lx, F + 2.9, lz), 0, 0.1, 0.55, WOOD_DARK)
		local core = B.disc(at(lx, F + 3.0, lz), 0, 0.52, 0.38, WARM_GLOW, Neon)
		B.disc(at(lx, F + 3.52, lz), 0, 0.12, 0.62, WOOD_DARK)
		if lanternLights < S.CoffeeLanternLightCap then
			lanternLights += 1
			addLight(core, S.LanternLightRange, S.LanternLightBrightness, shop, ctx)
		end
		local px, pz = t.X - 0.05, t.Y + 0.72
		B.disc(at(px, F + 2.9, pz), 0, 0.1, 0.95, WHITE)
		for k = 0, 2 do
			local cx, cz = px + math.cos(k * 2.1) * 0.2, pz + math.sin(k * 2.1) * 0.2
			B.disc(at(cx, F + 3.0, cz), 0, 0.09, 0.3, GINGER)
			B.part(Ball, Vector3.one * 0.07, at(cx, F + 3.1, cz), COAL)
		end
	end

	-- Small pastry case on the right counter end (clears cookie dome at x = 3.5).
	B.part(Block, v3(1.3, 0.14, 1.5), at(5.35, F + 3.77, 4.5), WOOD_DARK)
	B.part(Block, v3(1.22, 1.24, 1.4), at(5.35, F + 4.46, 4.5), WHITE, Glass).Transparency = 0.68
	B.part(Block, v3(1.14, 0.06, 1.28), at(5.35, F + 4.35, 4.5), WOOD)
	for _, o in { v3(-0.25, 0.25, -0.3), v3(0.25, 0.25, 0.25), v3(0, 0.82, 0) } do
		B.part(Ball, v3(0.42, 0.28, 0.34), at(5.35 + o.X, F + 3.7 + o.Y, 4.5 + o.Z), GINGER)
	end

	-- Chalkboard menu frame, chalk ledge & corner fairy bulbs (board is at (0, F+7.5, 8.0)).
	local mz = VillageHomesLayout.DEPTH / 2 - 1.0
	B.part(Block, v3(9.3, 0.18, 0.36), at(0, F + 9.18, mz), WOOD_DARK)
	B.part(Block, v3(9.3, 0.2, 0.55), at(0, F + 5.82, mz - 0.1), WOOD_DARK)
	for _, s in { -1, 1 } do
		B.part(Block, v3(0.18, 3.4, 0.36), at(s * 4.58, F + 7.5, mz), WOOD_DARK)
		B.bulb(at(s * 4.55, F + 9.22, mz - 0.18), WARM_GLOW, 0.34)
	end
	for i, col in { WHITE, GOLD, PINK_SOFT } do
		B.part(Block, v3(0.32, 0.08, 0.08), at(-1.6 + i * 0.8, F + 5.95, mz - 0.26), col)
	end
end

local function buildBakery(B: BlobmasParts.Builder, base: CFrame, shop: ShopState, ctx: Ctx)
	local function at(x: number, y: number, z: number): CFrame
		return base * cf(x, y, z)
	end

	-- Glowing gingerbread house centerpiece under a glass dome on the free center floor.
	local d, top = S.BakeryDomeSpot, F + 2.2
	B.disc(at(d.X, F + 0.1, d.Z), 0, 0.2, 1.8, WOOD_DARK)
	B.disc(at(d.X, F + 0.3, d.Z), 0, 1.7, 0.55, WOOD_DARK)
	B.disc(at(d.X, F + 2.0, d.Z), 0, 0.2, 2.6, WOOD)
	B.disc(at(d.X, top, d.Z), 0, 0.12, 2.3, SNOW, Snow)
	local house = B.part(Block, v3(1.2, 0.95, 1.05), at(d.X, top + 0.58, d.Z), GINGER)
	for _, s in { -1, 1 } do
		local roofCf = at(d.X, top + 1.24, d.Z + s * 0.3) * CFrame.Angles(math.rad(s * 38), 0, 0)
		B.part(Block, v3(1.36, 0.14, 0.82), roofCf, SNOW, Snow)
		B.bulb(at(d.X + s * 0.34, top + 0.62, d.Z - 0.54), WARM_GLOW, 0.24)
		B.bulb(at(d.X + s * 0.52, top + 1.1, d.Z - 0.55), if s < 0 then RED else PINE, 0.18)
	end
	B.part(Block, v3(0.28, 0.45, 0.08), at(d.X, top + 0.35, d.Z - 0.54), WARM_GLOW, Neon)
	B.part(Ball, v3(2.45, 2.35, 2.45), at(d.X, top + 0.95, d.Z), WHITE, Glass).Transparency = 0.72
	addLight(house, S.DomeLightRange, S.DomeLightBrightness, shop, ctx)

	-- Flour-dusted prep surface on the right half of the counter (near the oven).
	local prep = S.BakeryPrepSpot
	local board = B.part(Block, v3(2.2, 0.1, 1.4), at(prep.X, F + prep.Y + 0.05, prep.Z), WOOD)
	B.part(
		Cylinder,
		v3(0.85, 0.22, 0.22),
		at(prep.X + 0.55, F + prep.Y + 0.22, prep.Z - 0.2),
		GINGER
	)
	for _, sp in
		{ { -0.5, 0.2, 0.45 }, { -0.15, -0.25, 0.38 }, { 0.18, 0.32, 0.32 }, { -0.65, -0.3, 0.28 } }
	do
		B.disc(at(prep.X + sp[1], F + prep.Y + 0.1, prep.Z + sp[2]), 0, 0.03, sp[3], SNOW).Transparency =
			0.3
	end
	local flour = Instance.new("ParticleEmitter")
	flour.Color, flour.Rate, flour.LightEmission = ColorSequence.new(SNOW), S.BakeryFlourRate, 0.2
	flour.Lifetime, flour.Speed = NumberRange.new(0.8, 1.5), NumberRange.new(0.2, 0.6)
	flour.Size, flour.Transparency = NumberSequence.new(0.14, 0.04), NumberSequence.new(0.45, 1)
	flour.Parent = board
	table.insert(shop.emitters, flour)

	-- Brass cash register on the left counter end (>= 10 studs from the oven).
	local reg = S.BakeryRegisterSpot
	local rBase = at(reg.X, F + reg.Y, reg.Z)
	B.part(Block, v3(1.5, 0.48, 1.2), rBase * cf(0, 0.24, 0), GOLD, Metal)
	local drawerCf = rBase * cf(0, 0.22, -0.54)
	local drawer = B.part(Block, v3(1.2, 0.3, 0.22), drawerCf, WARM_GLOW, Metal)
	B.part(Block, v3(1.3, 0.72, 0.85), rBase * cf(0, 0.82, 0.14), GOLD, Metal)
	B.part(Block, v3(0.7, 0.32, 0.12), rBase * cf(0, 1.34, 0.1), WARM_GLOW, Neon)
	for k = -1, 1 do
		B.part(Block, v3(0.22, 0.1, 0.22), rBase * cf(k * 0.32, 0.62, -0.34), WHITE)
	end
	local chime = makeSound(drawer, S.RegisterSoundId, S.RegisterVolume, S.RegisterSpeed, ctx)
	local sparkle = makeSparkle(drawer, ColorSequence.new(GOLD, WARM_GLOW), 0.35)
	local anim: RegisterAnim =
		{ shop = shop, drawer = drawer, closedCf = drawerCf, startAt = 0, active = false }
	table.insert(ctx.registers, anim)
	local rp = reg + S.BakeryRegisterPromptOffset
	addPrompt(B, at(rp.X, F + rp.Y, rp.Z), "Ring up", "Cash Register", shop, ctx, function()
		anim.startAt, anim.active = os.clock(), true
		playSound(chime)
		sparkle:Emit(S.RegisterSparkleCount)
	end)
end

local function buildSweets(
	B: BlobmasParts.Builder,
	base: CFrame,
	model: Model,
	shop: ShopState,
	ctx: Ctx
)
	local function at(x: number, y: number, z: number): CFrame
		return base * cf(x, y, z)
	end

	-- Candy dispenser wheel handle + spinning trim on the existing red disc at (6, F+6, 4.8).
	local ws = S.SweetsWheelSpot
	local wheelCf = at(ws.X, F + ws.Y, ws.Z)
	local disc: Part? = nil
	for _, child in model:GetChildren() do
		if
			child:IsA("Part")
			and child.Shape == Cylinder
			and (child.Position - wheelCf.Position).Magnitude < 0.6
		then
			disc = child
			break
		end
	end
	local wParts: { WheelPart } = {}
	local function addW(
		shape: Enum.PartType,
		size: Vector3,
		off: CFrame,
		col: Color3,
		mat: Enum.Material?
	)
		table.insert(wParts, { part = B.part(shape, size, wheelCf * off, col, mat), offset = off })
	end
	for k = 0, 3 do
		local rot = CFrame.Angles(0, 0, k * math.pi / 2)
		addW(Block, v3(2.2, 0.22, 0.08), rot * cf(0, 0, -0.22), if k % 2 == 0 then WHITE else GOLD)
		addW(Ball, Vector3.one * 0.34, rot * cf(0.88, 0, -0.24), BULBS[k % #BULBS + 1], Neon)
	end
	addW(Cylinder, v3(0.24, 0.55, 0.55), cf(0, 0, -0.25) * WHEEL_DISC_ROT, GOLD, Metal)
	addW(Block, v3(1.05, 0.22, 0.22), cf(1.25, 0, -0.24), GOLD, Metal)
	addW(Cylinder, v3(0.55, 0.34, 0.34), cf(1.7, 0, -0.46) * WHEEL_DISC_ROT, RED)
	addW(Ball, Vector3.one * 0.4, cf(1.7, 0, -0.74), GOLD, Metal)

	local fx = B.part(Block, Vector3.one * 0.2, wheelCf * cf(0, 0, -0.35), WHITE)
	fx.Transparency = 1
	local candySparkle = makeSparkle(
		fx,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, BULBS[1]),
			ColorSequenceKeypoint.new(0.4, BULBS[5]),
			ColorSequenceKeypoint.new(0.75, BULBS[4]),
			ColorSequenceKeypoint.new(1, GOLD),
		}),
		0.4
	)
	local click = makeSound(fx, S.WheelClickSoundId, S.WheelClickVolume, S.WheelClickSpeed.Max, ctx)
	local anim: WheelAnim = {
		shop = shop,
		center = wheelCf,
		disc = disc,
		parts = wParts,
		click = click,
		baseAngle = 0,
		startAt = 0,
		lastNotch = 0,
		active = false,
	}
	table.insert(ctx.wheels, anim)
	local sp = S.SweetsPromptSpot
	addPrompt(B, at(sp.X, F + sp.Y, sp.Z), "Spin", "Candy Wheel", shop, ctx, function()
		if anim.active then
			return
		end
		anim.startAt, anim.lastNotch, anim.active = os.clock(), 0, true
		playSound(click, S.WheelClickSpeed.Max)
		candySparkle:Emit(S.WheelSparkleCount)
	end)

	-- Glowing jars of peppermint swirls and gumdrops along the Sweets counter.
	for i, x in { -3.6, -1.8, 0, 1.8, 3.6 } do
		local jBase = at(x, F + 3.7, if i % 2 == 0 then 4.7 else 4.35)
		local jar = B.disc(jBase, 0, 1.35, 1.05, WHITE, Glass)
		jar.Transparency = 0.56
		B.disc(jBase, 1.35, 0.16, 0.92, if i % 2 == 1 then RED else GOLD, Metal)
		if i % 2 == 1 then
			for k = 0, 3 do
				B.disc(jBase, 0.12 + k * 0.26, 0.18, 0.72, if k % 2 == 0 then RED else WHITE, Neon)
			end
		else
			for k = 1, 5 do
				local a, r = k * 1.25, if k == 5 then 0 else 0.24
				local cy = if k == 5 then 0.75 else 0.25 + (k % 2) * 0.35
				B.bulb(
					jBase * cf(math.cos(a) * r, cy, math.sin(a) * r),
					BULBS[k % #BULBS + 1],
					0.36
				)
			end
		end
		if i == 3 then
			addLight(jar, S.JarLightRange, S.JarLightBrightness, shop, ctx)
		end
	end
end

local function step(ctx: Ctx)
	if not ctx.grouped then
		local group = SoundFx.SfxGroup()
		if group then
			for _, s in ctx.sounds do
				s.SoundGroup = group
			end
			ctx.grouped = true
		end
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos, now = cam.CFrame.Position, os.clock()
	for _, shop in ctx.shops do
		local near = VillageShopsMath.withinDistance(camPos, shop.center, S.CullDistance)
		if near ~= shop.active then
			shop.active = near
			for _, l in shop.lights do
				l.Enabled = near
			end
			for _, pe in shop.emitters do
				pe.Enabled = near
			end
		end
	end
	for _, cat in ctx.cats do
		if not cat.active then
			continue
		end
		local elapsed = now - cat.startAt
		local total =
			math.max(S.CatBreathSeconds, S.CatHeartSeconds + (#cat.hearts - 1) * S.CatHeartStagger)
		if elapsed >= total or not cat.shop.active then
			cat.active, cat.body.Size, cat.body.CFrame = false, cat.baseSize, cat.baseCf
			for _, h in cat.hearts do
				h.gui.Enabled = false
			end
		else
			local sc = VillageShopsMath.breathScale(
				elapsed,
				S.CatBreathSeconds,
				S.CatBreathCycles,
				S.CatBreathScale
			)
			local xz = 1 + (sc - 1) * 0.4
			cat.body.Size = v3(cat.baseSize.X * xz, cat.baseSize.Y * sc, cat.baseSize.Z * xz)
			cat.body.CFrame = cat.baseCf * cf(0, (cat.body.Size.Y - cat.baseSize.Y) * 0.5, 0)
			for i, h in cat.hearts do
				local off, tr = VillageShopsMath.heartMotion(
					elapsed - (i - 1) * S.CatHeartStagger,
					S.CatHeartSeconds,
					i,
					#cat.hearts,
					S.CatHeartRise,
					S.CatHeartSpread
				)
				h.att.Position, h.label.TextTransparency = off, tr
				h.label.TextStrokeTransparency, h.gui.Enabled = 0.25 + 0.75 * tr, tr < 0.99
			end
		end
	end
	for _, reg in ctx.registers do
		if not reg.active then
			continue
		end
		local u = (now - reg.startAt) / S.RegisterDrawerSeconds
		if u >= 1 or not reg.shop.active then
			reg.active, reg.drawer.CFrame = false, reg.closedCf
		else
			reg.drawer.CFrame = reg.closedCf
				* cf(0, 0, -math.sin(u * math.pi) * S.RegisterDrawerSlide)
		end
	end
	for _, w in ctx.wheels do
		if not w.active then
			continue
		end
		local elapsed = now - w.startAt
		local delta, notch, done = VillageShopsMath.spinState(
			elapsed,
			S.WheelSpinSeconds,
			S.WheelSpinTurns,
			S.WheelClickNotches
		)
		if not w.shop.active then
			delta, done = S.WheelSpinTurns * 2 * math.pi, true
		elseif notch > w.lastNotch then
			w.lastNotch = notch
			local t = math.clamp(elapsed / S.WheelSpinSeconds, 0, 1)
			local spd = S.WheelClickSpeed.Max + (S.WheelClickSpeed.Min - S.WheelClickSpeed.Max) * t
			playSound(w.click, spd)
		end
		local angle = w.baseAngle + delta
		local spinCf = w.center * CFrame.Angles(0, 0, angle)
		if w.disc then
			w.disc.CFrame = spinCf * WHEEL_DISC_ROT
		end
		for _, rp in w.parts do
			rp.part.CFrame = spinCf * rp.offset
		end
		if done then
			w.baseAngle, w.active = angle % (2 * math.pi), false
		end
	end
end

function VillageShops.start(decorFolder: Folder)
	if not Config.Season.Christmas or decorFolder:FindFirstChild("VillageShops") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "VillageShops", decorFolder

	local slots = VillageHomesLayout.slots()
	local decorated: { [Instance]: boolean } = {}
	local ctx: Ctx = {
		conns = {},
		sounds = {},
		shops = {},
		cats = {},
		registers = {},
		wheels = {},
		lightCount = 0,
		grouped = false,
	}

	local function onBuilding(inst: Instance)
		if not inst:IsA("Model") or decorated[inst] or not inst:IsDescendantOf(decorFolder) then
			return
		end
		local kind = inst.Name
		if kind ~= "Coffee" and kind ~= "Bakery" and kind ~= "Sweets" then
			return
		end
		local boxCf = inst:GetBoundingBox()
		local pivot = boxCf.Position
		local bestIdx: number?, bestDist = nil, math.huge
		for i, slot in slots do
			if slot.kind == kind then
				local d =
					v3(pivot.X - slot.base.Position.X, 0, pivot.Z - slot.base.Position.Z).Magnitude
				if d < bestDist then
					bestIdx, bestDist = i, d
				end
			end
		end
		if not bestIdx then
			return
		end
		decorated[inst] = true
		local base = slots[bestIdx].base + v3(0, VillageHomesLayout.lift(bestIdx), 0)
		local sub = Instance.new("Folder")
		sub.Name, sub.Parent = kind .. "Props", folder
		local B = BlobmasParts.makeBuilder(sub)
		local shop: ShopState = {
			center = (base * cf(0, F + 4, 0)).Position,
			lights = {},
			emitters = {},
			active = true,
		}
		table.insert(ctx.shops, shop)
		if kind == "Coffee" then
			buildCoffee(B, base, shop, ctx)
		elseif kind == "Bakery" then
			buildBakery(B, base, shop, ctx)
		else
			buildSweets(B, base, inst, shop, ctx)
		end
	end

	for _, inst in CollectionService:GetTagged("VillageBuilding") do
		onBuilding(inst)
	end
	table.insert(
		ctx.conns,
		CollectionService:GetInstanceAddedSignal("VillageBuilding"):Connect(onBuilding)
	)
	table.insert(
		ctx.conns,
		RunService.Heartbeat:Connect(function()
			step(ctx)
		end)
	)

	local cleaned = false
	local function teardown()
		if cleaned then
			return
		end
		cleaned = true
		for _, c in ctx.conns do
			c:Disconnect()
		end
		table.clear(ctx.conns)
	end
	table.insert(ctx.conns, folder.Destroying:Connect(teardown))
	table.insert(ctx.conns, decorFolder.Destroying:Connect(teardown))
	table.insert(
		ctx.conns,
		folder.AncestryChanged:Connect(function()
			if not folder:IsDescendantOf(game) then
				teardown()
			end
		end)
	)
end

return VillageShops
