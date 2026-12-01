--!strict
-- Toy workshop + bookshop interiors (issue #235): cosmetic, client-only props inside the Toys
-- and Books village shops. Toys: a little train on a floor track, a jack-in-the-box, shelves of
-- wooden toys. Books: tall bookcases, a reading nook, a snow globe cabinet, a secret bookcase
-- to a cozy alcove, and four lore books. Nothing here grants items or currency. One shared
-- Heartbeat; rooms farther than ToyBook.CullDistance from the camera pause and their lights go off.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local ToyBookMath = require(ReplicatedStorage.Shared.ToyBookMath)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)
local SoundFx = require(script.Parent.SoundFx)

local CFG = Config.Season.ToyBook
local F = VillageHomesLayout.FLOOR
local BACK = VillageHomesLayout.DEPTH / 2 - VillageHomesLayout.WALL -- the room's wall faces, at +/-BACK
local v3, cf, rad = Vector3.new, CFrame.new, math.rad
local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT, BULBS = BlobmasParts.UPRIGHT, BlobmasParts.BULBS
local WHITE, SNOW, RED, GOLD =
	BlobmasParts.WHITE, BlobmasParts.SNOW, BlobmasParts.RED, BlobmasParts.GOLD
local PINE, GINGER, COAL = BlobmasParts.PINE, BlobmasParts.GINGER, BlobmasParts.COAL
local Wood, Fabric, Glass = Enum.Material.Wood, Enum.Material.Fabric, Enum.Material.Glass

local WOOD, WOOD_DARK = Color3.fromRGB(120, 82, 52), Color3.fromRGB(82, 54, 36)
local WARM = Color3.fromRGB(255, 185, 85)
local BLUE, PEACH = Color3.fromRGB(80, 145, 210), Color3.fromRGB(255, 214, 180)
local PAPER, PLUM = Color3.fromRGB(240, 230, 208), Color3.fromRGB(140, 90, 170)
local BOOK_COLORS = { RED, PINE, BLUE, PLUM, GOLD, GINGER }
local LORE_COLORS = { RED, PINE, BLUE, PLUM }

-- The secret bookcase hides this room-space alcove (left-front corner, between the existing
-- left shelf, the front wall and the door; clear of the stools, table and door swing).
local ALCOVE_X0, ALCOVE_X1, ALCOVE_Z1 = -8.8, -4.6, -4

type Shop = { center: Vector3, active: boolean, lights: { PointLight } }
type Anim = { shop: Shop, run: (now: number) -> boolean, rest: () -> () }
type Reader = {
	gui: ScreenGui,
	title: TextLabel,
	body: TextLabel,
	close: TextButton,
	shop: Shop?,
}
type Ctx = {
	conns: { RBXScriptConnection },
	shops: { Shop },
	always: { Anim },
	running: { Anim },
	reader: Reader?,
	lightCount: number,
	nextCheck: number,
}

local ToyBook = {}

local function closeReader(reader: Reader)
	reader.gui.Enabled, reader.shop = false, nil
	if GuiService.SelectedObject == reader.close then
		GuiService.SelectedObject = nil
	end
end

local function makeReader(): Reader?
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ToyBookLore", false, 30, false
	local frame = Instance.new("Frame")
	frame.AnchorPoint, frame.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	frame.Size, frame.BackgroundColor3 = UDim2.new(0.86, 0, 0, 300), PAPER
	frame.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, 360)
	limit.Parent = frame
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 16)
	round.Parent = frame
	local function text(pos: UDim2, size: UDim2, color: Color3, font: Enum.Font): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.Position, l.Size = 1, pos, size
		l.Font, l.TextColor3, l.TextScaled, l.TextWrapped = font, color, true, true
		l.Parent = frame
		return l
	end
	local title =
		text(UDim2.new(0.05, 0, 0, 12), UDim2.new(0.9, 0, 0, 40), WOOD_DARK, Enum.Font.FredokaOne)
	local body =
		text(UDim2.new(0.06, 0, 0, 62), UDim2.new(0.88, 0, 1, -140), WOOD, Enum.Font.GothamMedium)
	body.TextXAlignment, body.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 24
	cap.Parent = body
	local close = Instance.new("TextButton") -- big enough for a thumb or a gamepad cursor
	close.AnchorPoint, close.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12)
	close.Size, close.Text, close.Font = UDim2.fromOffset(170, 52), "Close", Enum.Font.FredokaOne
	close.TextSize, close.TextColor3, close.BackgroundColor3 = 24, WHITE, PINE
	close.Parent = frame
	local button = Instance.new("UICorner")
	button.CornerRadius = UDim.new(0, 12)
	button.Parent = close
	gui.Parent = playerGui
	local reader: Reader = { gui = gui, title = title, body = body, close = close, shop = nil }
	close.Activated:Connect(function()
		closeReader(reader)
	end)
	return reader
end

local function showBook(ctx: Ctx, shop: Shop, index: number)
	ctx.reader = ctx.reader or makeReader()
	local reader, book = ctx.reader, CFG.Lore[index]
	if not reader or not book then
		return
	end
	reader.title.Text, reader.body.Text = book.Title, book.Text
	reader.gui.Enabled, reader.shop = true, shop
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = reader.close
	end
end

local function addPrompt(
	B: BlobmasParts.Builder,
	pos: CFrame,
	action: string,
	obj: string,
	ctx: Ctx,
	onTrigger: () -> ()
): ProximityPrompt
	local anchor = B.part(Block, Vector3.one * 0.2, pos, WHITE)
	anchor.Transparency = 1
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText = action, obj
	p.MaxActivationDistance, p.RequiresLineOfSight = CFG.PromptDistance, false
	p.Parent = anchor
	local nextAt = 0
	table.insert(
		ctx.conns,
		p.Triggered:Connect(function()
			local now = os.clock()
			if now >= nextAt then
				nextAt = now + CFG.PromptCooldown
				onTrigger()
			end
		end)
	)
	return p
end

-- A one-shot animation: `frame` runs each Heartbeat while it is in ctx.running; when it ends (or
-- the room is culled) `rest` puts every part back. Returns the function that starts or restarts it.
local function oneShot(
	ctx: Ctx,
	shop: Shop,
	duration: number,
	frame: (elapsed: number) -> (),
	rest: () -> ()
): () -> ()
	local startAt = 0
	local anim: Anim = {
		shop = shop,
		rest = rest,
		run = function(now: number): boolean
			local elapsed = now - startAt
			if elapsed >= duration then
				return false
			end
			frame(elapsed)
			return true
		end,
	}
	return function()
		startAt = os.clock()
		if not table.find(ctx.running, anim) then
			table.insert(ctx.running, anim)
		end
	end
end

local function addLight(parent: BasePart, shop: Shop, ctx: Ctx)
	if ctx.lightCount >= CFG.MaxLights then
		return
	end
	ctx.lightCount += 1
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = WARM, CFG.LightRange, CFG.LightBrightness
	light.Parent = parent
	table.insert(shop.lights, light)
end

local function newModel(parent: Instance, pivot: CFrame): (Model, BlobmasParts.Builder)
	local model = Instance.new("Model")
	model.WorldPivot, model.Parent = pivot, parent
	return model, BlobmasParts.makeBuilder(model)
end

-- A lore book lying flat; `pos` is the middle of its cover on the surface it rests on.
local function loreBook(B: BlobmasParts.Builder, pos: CFrame, color: Color3)
	B.part(Block, v3(1.1, 0.1, 0.85), pos * cf(0, 0.05, 0), color)
	B.part(Block, v3(1.0, 0.14, 0.78), pos * cf(0.04, 0.17, 0), WHITE)
	B.part(Block, v3(1.1, 0.1, 0.85), pos * cf(0, 0.29, 0), color)
	B.bulb(pos * cf(0, 0.36, 0), GOLD, 0.2)
end

-- A bookcase whose local -Z is the book side; `at` is the middle of its floor footprint.
local function bookcase(
	B: BlobmasParts.Builder,
	at: CFrame,
	width: number,
	height: number,
	depth: number,
	rng: Random,
	solid: boolean
)
	local frame =
		B.part(Block, v3(width, height, depth), at * cf(0, height / 2, 0), WOOD_DARK, Wood)
	frame.CanCollide = solid
	local face = -depth / 2
	for row = 0, 3 do
		local y = 0.8 + row * (height - 2.4) / 3
		B.part(Block, v3(width, 0.2, 0.3), at * cf(0, y, face - 0.05), WOOD)
		local x = -width / 2 + 0.3
		while x < width / 2 - 0.5 do
			local w, h = rng:NextNumber(0.28, 0.42), rng:NextNumber(0.9, 1.4)
			B.part(
				Block,
				v3(w, h, 0.6),
				at * cf(x + w / 2, y + 0.1 + h / 2, face + 0.15),
				BlobmasParts.pick(rng, BOOK_COLORS)
			)
			x += w + 0.06
		end
	end
end

local function buildToys(
	parent: Instance,
	B: BlobmasParts.Builder,
	base: CFrame,
	shop: Shop,
	ctx: Ctx,
	rng: Random
)
	local function at(x: number, y: number, z: number): CFrame
		return base * cf(x, y, z)
	end
	-- Looks along `dir` (room X, Z) from `p`, in room space.
	local function facing(p: Vector2, y: number, dir: Vector2): CFrame
		return base * CFrame.lookAt(v3(p.X, y, p.Y), v3(p.X + dir.X, y, p.Y + dir.Y))
	end

	-- Floor track: two rails and a ring of ties.
	local c, r = CFG.TrainCenter, CFG.TrainRadius
	local rails, ties = 20, 14
	local segment = 2 * math.pi * r / rails + 0.08
	for i = 0, rails - 1 do
		local a = i / rails * 2 * math.pi
		for _, off in { -0.3, 0.3 } do
			local p, tan = ToyBookMath.ringPoint(c, r + off, a)
			B.part(
				Block,
				v3(0.1, 0.1, segment),
				facing(p, F + 0.15, tan),
				COAL,
				Enum.Material.Metal
			)
		end
	end
	for i = 0, ties - 1 do
		local p = ToyBookMath.ringPoint(c, r, i / ties * 2 * math.pi)
		B.part(Block, v3(0.3, 0.08, 1.0), facing(p, F + 0.12, c - p), WOOD_DARK, Wood)
	end

	-- Engine and cars; each is a model moved as one piece. Local -Z is the way it travels.
	local cars: { Model } = {}
	local colors = { BLUE, GOLD, PINE }
	for k = 0, CFG.TrainCars - 1 do
		local model, M = newModel(parent, at(c.X, F + 0.55, c.Y))
		local o = model.WorldPivot
		for _, sx in { -0.55, 0.55 } do
			for _, sz in { -0.45, 0.45 } do
				M.part(Cylinder, v3(0.12, 0.5, 0.5), o * cf(sx, -0.3, sz), COAL)
			end
		end
		if k == 0 then
			local boiler = o * CFrame.Angles(0, rad(90), 0) * cf(0, 0.1, 0.1)
			M.part(Cylinder, v3(1.6, 0.9, 0.9), boiler, RED)
			M.part(Block, v3(1.0, 1.1, 0.8), o * cf(0, 0.3, 0.75), BLUE)
			M.part(Block, v3(1.2, 0.12, 1.0), o * cf(0, 0.9, 0.75), WOOD_DARK)
			M.part(Cylinder, v3(0.5, 0.3, 0.3), o * cf(0, 0.75, -0.55) * UPRIGHT, COAL)
			M.bulb(o * cf(0, 0.1, -0.75), GOLD, 0.3)
		else
			M.part(Block, v3(1.1, 0.5, 1.3), o * cf(0, -0.05, 0), colors[(k - 1) % #colors + 1])
			M.part(Block, v3(0.6, 0.4, 0.6), o * cf(0, 0.35, 0), BlobmasParts.pick(rng, BULBS))
		end
		table.insert(cars, model)
	end
	table.insert(ctx.always, {
		shop = shop,
		rest = function() end,
		run = function(now: number): boolean
			for k, model in cars do
				local a = ToyBookMath.carAngle(now, CFG.TrainLapSeconds, CFG.TrainSpacing, k - 1)
				local p, tan = ToyBookMath.ringPoint(c, r, a)
				model:PivotTo(facing(p, F + 0.55, tan))
			end
			return true
		end,
	})

	-- Jack-in-the-box: a head on a spring pops out on a prompt.
	local j = CFG.JackSpot
	local top = F + 1.8
	B.part(Block, v3(2, 1.8, 2), at(j.X, F + 0.9, j.Y), RED).CanCollide = true
	for _, y in { 0.5, 1.3 } do
		B.part(Block, v3(2.05, 0.3, 2.05), at(j.X, F + y, j.Y), GOLD)
	end
	local lid = B.part(Block, v3(2.1, 0.2, 2.1), at(j.X, top + 0.1, j.Y), BLUE)
	local hinge = at(j.X, top, j.Y + 1) -- the lid swings up from its back edge
	local restY = top - 1.6 -- head center while hidden inside the box
	local head, H = newModel(parent, at(j.X, restY, j.Y))
	local ho = head.WorldPivot
	H.part(Ball, Vector3.one * 1.3, ho, PEACH)
	H.part(Ball, v3(0.8, 1.0, 0.8), ho * cf(0, 0.85, 0), PINE)
	H.bulb(ho * cf(0, 1.4, 0), GOLD, 0.3)
	for _, s in { -1, 1 } do
		H.bulb(ho * cf(s * 0.25, 0.1, -0.6), COAL, 0.2)
	end
	H.part(Ball, Vector3.one * 0.25, ho * cf(0, -0.05, -0.66), RED)
	H.part(Block, v3(0.5, 0.08, 0.05), ho * cf(0, -0.28, -0.6), COAL)
	local spring =
		B.part(Cylinder, v3(0.05, 0.5, 0.5), at(j.X, top, j.Y) * UPRIGHT, GOLD, Enum.Material.Metal)
	local function pose(ext: number, tilt: number)
		local y = restY + ext * CFG.JackRise
		head:PivotTo(at(j.X, y, j.Y) * CFrame.Angles(0, 0, tilt))
		local len = math.max(0.05, y - 0.65 - top)
		spring.Size, spring.CFrame = v3(len, 0.5, 0.5), at(j.X, top + len / 2, j.Y) * UPRIGHT
		lid.CFrame = hinge * CFrame.Angles(ext * rad(110), 0, 0) * cf(0, 0.1, -1)
	end
	pose(0, 0)
	local startJack = oneShot(ctx, shop, CFG.JackSeconds, function(e: number)
		pose(
			ToyBookMath.pulse(e / CFG.JackSeconds, CFG.JackRamp),
			ToyBookMath.wobble(e, CFG.JackSeconds, CFG.JackShake)
		)
	end, function()
		pose(0, 0)
	end)
	addPrompt(B, at(j.X, F + 3.2, j.Y), "Open", "Jack-in-the-Box", ctx, function()
		startJack()
		SoundFx.Play("Boing", at(j.X, top, j.Y).Position)
	end)

	-- Two wall shelves of wooden toys over the counter.
	for _, y in { 8.2, 10.2 } do -- above the shopkeeper's head and hat (#238)
		B.part(Block, v3(13, 0.25, 1.1), at(0, y, BACK - 0.55), WOOD_DARK, Wood)
		for x = -6, 6, 1.3 do
			local kind, color, z = rng:NextInteger(1, 4), BlobmasParts.pick(rng, BULBS), BACK - 0.6
			if kind == 1 then
				B.part(Block, Vector3.one * 0.9, at(x, y + 0.57, z), color, Wood)
			elseif kind == 2 then
				B.part(Ball, Vector3.one * 0.9, at(x, y + 0.57, z), color)
			elseif kind == 3 then
				B.part(Cylinder, v3(0.7, 0.9, 0.9), at(x, y + 0.5, z) * UPRIGHT, color, Wood)
			else
				B.part(Block, v3(0.5, 1.3, 0.5), at(x, y + 0.77, z), color, Wood)
			end
		end
	end
end

local function buildBooks(
	parent: Instance,
	B: BlobmasParts.Builder,
	base: CFrame,
	shop: Shop,
	ctx: Ctx,
	rng: Random
)
	local function at(x: number, y: number, z: number): CFrame
		return base * cf(x, y, z)
	end
	local function disc(
		x: number,
		z: number,
		y: number,
		h: number,
		w: number,
		color: Color3,
		m: Enum.Material?
	): Part
		return B.disc(at(x, F, z), y, h, w, color, m)
	end
	-- Lore book `index` lying at room (x, z) on a surface y studs above the room origin.
	local function lore(index: number, x: number, y: number, z: number): ProximityPrompt
		local pos = at(x, y, z) * CFrame.Angles(0, rad(rng:NextInteger(-25, 25)), 0)
		loreBook(B, pos, LORE_COLORS[index])
		return addPrompt(B, at(x, y + 0.9, z), "Read", "Lore Book", ctx, function()
			SoundFx.Play("Click", pos.Position)
			showBook(ctx, shop, index)
		end)
	end

	-- Tall bookcases: back-left, and front-right facing into the room.
	bookcase(B, at(-7.1, F, BACK - 0.6), 3.4, 9, 1.2, rng, true)
	bookcase(B, at(6.7, F, -BACK + 0.6) * CFrame.Angles(0, math.pi, 0), 4, 9, 1.2, rng, true)

	-- Lore books on the reading table, a lectern, and the nook's side table.
	lore(1, -0.7, F + 2.9, 0.9)
	disc(-7.2, 1.2, 0, 3, 0.5, WOOD_DARK)
	disc(-7.2, 1.2, 3, 0.25, 1.6, WOOD, Wood)
	lore(3, -7.2, F + 3.25, 1.2)

	-- Reading nook: rug, armchair, floor lamp, side table.
	disc(6.8, -1.2, 0.1, 0.06, 4.2, RED, Fabric)
	B.part(Block, v3(2, 0.9, 2), at(6.9, F + 0.45, -1.2), PLUM, Fabric)
	B.part(Block, v3(0.5, 2.4, 2), at(7.95, F + 1.2, -1.2), PLUM, Fabric)
	for _, s in { -1, 1 } do
		B.part(Block, v3(2, 0.4, 0.4), at(6.9, F + 1.1, -1.2 + s * 0.8), PLUM, Fabric)
	end
	disc(7.9, -3.4, 0, 4.2, 0.2, COAL)
	local shadeCf = at(7.9, F + 4.7, -3.4) * UPRIGHT
	addLight(B.part(Cylinder, v3(1.0, 1.3, 1.3), shadeCf, PAPER, Enum.Material.Neon), shop, ctx)
	disc(7.2, 1.4, 0, 2, 0.4, WOOD_DARK)
	disc(7.2, 1.4, 2, 0.2, 1.8, WOOD, Wood)
	lore(2, 7.2, F + 2.2, 1.4)

	-- Snow globe cabinet: the globes swirl and shake on a prompt.
	local g = CFG.GlobeSpot
	B.part(Block, v3(3.4, 4.2, 1.2), at(g.X, F + 2.1, g.Y), WOOD_DARK, Wood).CanCollide = true
	for _, s in { -1, 1 } do
		B.part(Block, v3(1.4, 3.4, 0.1), at(g.X + s * 0.8, F + 2.1, g.Y - 0.62), WOOD, Wood)
	end
	local globes: { { model: Model, pivot: CFrame, flakes: ParticleEmitter } } = {}
	for i = 1, CFG.GlobeCount do
		local x = g.X + (i - (CFG.GlobeCount + 1) / 2) * 0.85
		local model, G = newModel(parent, at(x, F + 4.2, g.Y - 0.1))
		local o = model.WorldPivot
		G.part(
			Cylinder,
			v3(0.3, 0.75, 0.75),
			o * cf(0, 0.15, 0) * UPRIGHT,
			GOLD,
			Enum.Material.Metal
		)
		local glass = G.part(Ball, Vector3.one * 0.95, o * cf(0, 0.75, 0), WHITE, Glass)
		glass.Transparency = 0.55
		G.part(Ball, Vector3.one * 0.4, o * cf(0, 0.55, 0), PINE)
		G.part(Ball, Vector3.one * 0.18, o * cf(0, 0.8, 0), SNOW)
		local flakes = Instance.new("ParticleEmitter")
		flakes.Color, flakes.Rate, flakes.LightEmission = ColorSequence.new(SNOW), 0, 0.4
		flakes.Lifetime, flakes.Speed = NumberRange.new(1.5, 2.2), NumberRange.new(0.8, 1.6)
		flakes.Drag, flakes.SpreadAngle = 2.5, Vector2.new(180, 180)
		flakes.Acceleration, flakes.Size = v3(0, -0.6, 0), NumberSequence.new(0.07)
		flakes.Parent = glass
		table.insert(globes, { model = model, pivot = o, flakes = flakes })
	end
	local function shake(angle: number)
		for i, globe in globes do
			globe.model:PivotTo(
				globe.pivot * CFrame.Angles(0, 0, if i % 2 == 0 then -angle else angle)
			)
		end
	end
	local startGlobes = oneShot(ctx, shop, CFG.GlobeSeconds, function(e: number)
		shake(ToyBookMath.wobble(e, CFG.GlobeSeconds, CFG.GlobeShake))
	end, function()
		shake(0)
	end)
	addPrompt(B, at(g.X, F + 5.6, g.Y - 0.9), "Shake", "Snow Globes", ctx, function()
		startGlobes()
		for _, globe in globes do
			globe.flakes:Emit(CFG.GlobeFlakes)
		end
		SoundFx.Play("TreeLit", at(g.X, F + 4.5, g.Y).Position)
	end)

	-- Secret alcove: a thin wall on its right, a hinged bookcase in front. The bookcase never
	-- collides, so nobody can be shut in; the alcove's own book is only readable while it is open.
	local zMid, width = (-BACK + ALCOVE_Z1) / 2, ALCOVE_X1 - ALCOVE_X0
	local wall =
		B.part(Block, v3(0.4, 9, ALCOVE_Z1 + BACK), at(ALCOVE_X1 + 0.2, F + 4.5, zMid), PAPER)
	wall.CanCollide = true
	local hingeCf = at(ALCOVE_X1, F, ALCOVE_Z1)
	local door, D = newModel(parent, hingeCf)
	local doorCf = hingeCf * cf(-width / 2, 0, 0) * CFrame.Angles(0, math.pi, 0)
	bookcase(D, doorCf, width, 8.8, 0.6, rng, false)
	disc(-6.7, -6.3, 0.1, 0.06, 3.2, RED, Fabric)
	B.part(Ball, v3(2.2, 1.5, 2.2), at(-7.6, F + 0.75, -6.9), PLUM, Fabric)
	disc(-5.6, -5.3, 0, 1.4, 1.2, WOOD, Wood)
	for i = 0, 4 do
		B.bulb(
			at(-8.3 + i * 0.95, F + 7.3 - (i % 2) * 0.3, -BACK + 0.2),
			BULBS[i % #BULBS + 1],
			0.35
		)
	end
	addLight(B.bulb(at(-6.7, F + 5.5, -6.1), WARM, 0.6), shop, ctx)
	local alcoveBook = lore(4, -5.6, F + 1.4, -5.3)
	alcoveBook.Enabled = false
	local function swing(open: number)
		door:PivotTo(hingeCf * CFrame.Angles(0, open * rad(CFG.SecretOpenDegrees), 0))
		alcoveBook.Enabled = open > 0.5
	end
	local startDoor = oneShot(ctx, shop, CFG.SecretSeconds, function(e: number)
		swing(ToyBookMath.pulse(e / CFG.SecretSeconds, CFG.SecretRamp))
	end, function()
		swing(0)
	end)
	addPrompt(B, at(-6.7, F + 3.2, ALCOVE_Z1 + 0.9), "Push", "Bookcase", ctx, function()
		startDoor()
		SoundFx.Play("Click", at(ALCOVE_X1, F + 3, ALCOVE_Z1).Position)
	end)
end

local function step(ctx: Ctx)
	local now = os.clock()
	if now >= ctx.nextCheck then
		ctx.nextCheck = now + CFG.CheckSeconds
		local cam = workspace.CurrentCamera
		for _, shop in ctx.shops do
			local on = cam ~= nil
				and ToyBookMath.withinDistance(cam.CFrame.Position, shop.center, CFG.CullDistance)
			if on ~= shop.active then
				shop.active = on
				for _, light in shop.lights do
					light.Enabled = on
				end
			end
		end
		local reader = ctx.reader
		if reader and reader.shop and not reader.shop.active then
			closeReader(reader)
		end
	end
	for _, anim in ctx.always do
		if anim.shop.active then
			anim.run(now)
		end
	end
	for i = #ctx.running, 1, -1 do
		local anim = ctx.running[i]
		if not anim.shop.active or not anim.run(now) then
			anim.rest()
			table.remove(ctx.running, i)
		end
	end
end

function ToyBook.start(decorFolder: Folder)
	if not Config.Season.Christmas or decorFolder:FindFirstChild("ToyBook") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "ToyBook", decorFolder
	local slots = VillageHomesLayout.slots()
	local ctx: Ctx = {
		conns = {},
		shops = {},
		always = {},
		running = {},
		reader = nil,
		lightCount = 0,
		nextCheck = 0,
	}
	local decorated: { [Instance]: boolean } = {}
	local rng = Random.new(CFG.Seed)

	local function onBuilding(inst: Instance)
		local kind = inst.Name
		if
			not inst:IsA("Model")
			or decorated[inst]
			or (kind ~= "Toys" and kind ~= "Books")
			or not inst:IsDescendantOf(decorFolder)
		then
			return
		end
		local pivot = inst:GetBoundingBox().Position
		local bestIdx: number?, bestDist = nil, math.huge
		for i, slot in slots do
			local d =
				v3(pivot.X - slot.base.Position.X, 0, pivot.Z - slot.base.Position.Z).Magnitude
			if slot.kind == kind and d < bestDist then
				bestIdx, bestDist = i, d
			end
		end
		if not bestIdx then
			return
		end
		decorated[inst] = true
		local base = slots[bestIdx].base + v3(0, VillageHomesLayout.lift(bestIdx), 0)
		local sub = Instance.new("Folder")
		sub.Name, sub.Parent = kind .. "Props", folder
		local shop: Shop =
			{ center = (base * cf(0, F + 4, 0)).Position, active = true, lights = {} }
		table.insert(ctx.shops, shop)
		local B = BlobmasParts.makeBuilder(sub)
		if kind == "Toys" then
			buildToys(sub, B, base, shop, ctx, rng)
		else
			buildBooks(sub, B, base, shop, ctx, rng)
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
		if ctx.reader then
			closeReader(ctx.reader)
			ctx.reader.gui:Destroy()
			ctx.reader = nil
		end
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

return ToyBook
