--!strict
-- Village magic (issue #214): paper sky lanterns that rise over the lake and the village (more
-- as the sky darkens), wisps with trails that circle the candy-cane lamps and keep the player
-- company, slow giant ice snowflakes over the plaza and lake, and candles floating under the
-- ceilings of the Coffee and Books shops. Cosmetic and client only. Every motion is a function
-- of server time, so all players see the same thing. One Heartbeat loop moves pooled models;
-- anything farther than Magic.CullDistance from the camera is hidden and not animated, and
-- lanterns and candles (with their light) hold still while out of view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local FloatingMagicMath = require(ReplicatedStorage.Shared.FloatingMagicMath)
local SkyMoods = require(ReplicatedStorage.Shared.SkyMoods)
local ViewMath = require(ReplicatedStorage.Shared.ViewMath)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)

local MAGIC = Config.Season.Magic
local SKY = Config.Season.Sky
local LANTERN, WISP, FLAKE, CANDLE = MAGIC.Lanterns, MAGIC.Wisps, MAGIC.Snowflakes, MAGIC.Candles

local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local bob, mix = FloatingMagicMath.bob, FloatingMagicMath.mix

local TAU = 2 * math.pi
local QUARTER = math.pi / 2 -- a quarter turn of phase turns a sine into a cosine
local SIXTH = math.pi / 3 -- six snowflake arms
local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5)) -- spreads phases so no two items move alike

local WARM = Color3.fromRGB(255, 185, 85)
local PAPER = Color3.fromRGB(255, 214, 150)
local WOOD = Color3.fromRGB(120, 82, 52)
local ICE = Color3.fromRGB(170, 225, 255)
local IVORY = Color3.fromRGB(255, 248, 228)
local WISP_COLORS = { BlobmasParts.GOLD, Color3.fromRGB(140, 230, 255) } -- golden and icy cyan
local AREAS = { Config.Season.Scenes.Lake.Center, Config.Season.Village.Center }

-- Every pooled thing is a Model that sits in the folder only while it is near enough to see.
type Item = { root: Model, parent: Instance, shown: boolean }
type Lantern = {
	root: Model,
	parent: Instance,
	shown: boolean,
	glow: Part,
	frame: { Part },
	light: PointLight,
	index: number,
	phase: number,
	cycle: number,
	enabled: boolean,
	spawn: Vector3,
	fade: number,
}
type Wisp = {
	root: Model,
	parent: Instance,
	shown: boolean,
	trail: Trail,
	part: Part,
	companion: boolean,
	lamp: number, -- index into the lamp list; 0 while unused
	resumeAt: number,
}
type Flake = { root: Model, parent: Instance, shown: boolean, home: Vector3, phase: number }
type Candle = { root: Model, parent: Instance, shown: boolean, pivot: CFrame, phase: number }

local FloatingMagic = {}

local function show(item: Item, on: boolean)
	if item.shown ~= on then
		item.shown = on
		item.root.Parent = if on then item.parent else nil
	end
end

local function newModel(): (Model, BlobmasParts.Builder)
	local model = Instance.new("Model")
	return model, BlobmasParts.makeBuilder(model)
end

local function buildLantern(parent: Instance, index: number): Lantern
	local model, B = newModel()
	local size, post = LANTERN.Size, LANTERN.Frame
	local glow = B.part(Block, size, CFrame.identity, PAPER, Enum.Material.Neon)
	model.PrimaryPart = glow
	local frame: { Part } = {}
	for _, y in { -1, 1 } do
		local plate = Vector3.new(size.X + post, post, size.Z + post)
		local at = CFrame.new(0, y * (size.Y + post) / 2, 0)
		table.insert(frame, B.part(Block, plate, at, WOOD, Enum.Material.Wood))
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local post3 = Vector3.new(post, size.Y, post)
			local at = CFrame.new(x * size.X / 2, 0, z * size.Z / 2)
			table.insert(frame, B.part(Block, post3, at, WOOD, Enum.Material.Wood))
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range = WARM, LANTERN.LightRange
	light.Parent = glow
	return {
		root = model,
		parent = parent,
		shown = false,
		glow = glow,
		frame = frame,
		light = light,
		index = index,
		phase = index * GOLDEN_ANGLE,
		cycle = -1,
		enabled = false,
		spawn = Vector3.zero,
		fade = -1,
	}
end

local function buildWisp(parent: Instance, companion: boolean): Wisp
	local model, B = newModel()
	local size = Vector3.one * WISP.Size
	local part = B.part(Ball, size, CFrame.identity, WISP_COLORS[1], Enum.Material.Neon)
	model.PrimaryPart = part
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, WISP.TrailWidth / 2, 0)
	bottom.Position = Vector3.new(0, -WISP.TrailWidth / 2, 0)
	top.Parent, bottom.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Lifetime = WISP.TrailSeconds
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.Parent = part
	return {
		root = model,
		parent = parent,
		shown = false,
		trail = trail,
		part = part,
		companion = companion,
		lamp = 0,
		resumeAt = 0,
	}
end

-- Three crossing bars make six arms; each arm end carries a pair of angled branches.
local function buildFlake(parent: Instance, home: Vector3, phase: number): Flake
	local model, B = newModel()
	local length, width, thick = FLAKE.ArmLength, FLAKE.ArmWidth, FLAKE.Thickness
	local branch = length * FLAKE.BranchShare
	local function ice(size: Vector3, at: CFrame): Part
		local p = B.part(Block, size, at, ICE, Enum.Material.Neon)
		p.Transparency = FLAKE.Transparency
		return p
	end
	for k = 0, 2 do
		local arm = CFrame.Angles(0, k * SIXTH, 0)
		local bar = ice(Vector3.new(2 * length, thick, width), arm)
		model.PrimaryPart = model.PrimaryPart or bar
		for _, tip in { -1, 1 } do
			for _, side in { -1, 1 } do
				ice(
					Vector3.new(branch, thick, width * FLAKE.BranchWidthShare),
					arm
						* CFrame.new(tip * length * FLAKE.BranchAt, 0, 0)
						* CFrame.Angles(0, side * SIXTH, 0)
						* CFrame.new(tip * branch / 2, 0, 0)
				)
			end
		end
	end
	return { root = model, parent = parent, shown = false, home = home, phase = phase }
end

local function buildCandle(parent: Instance, home: CFrame, phase: number): Candle
	local model, B = newModel()
	local wax = B.part(
		Cylinder,
		Vector3.new(CANDLE.WaxHeight, CANDLE.WaxWidth, CANDLE.WaxWidth),
		home * BlobmasParts.UPRIGHT,
		IVORY
	)
	model.PrimaryPart = wax
	local flame = CANDLE.FlameSize
	local at = home * CFrame.new(0, CANDLE.WaxHeight / 2 + flame * 0.6, 0)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = WARM, CANDLE.LightRange, CANDLE.LightBrightness
	light.Parent =
		B.part(Ball, Vector3.new(flame, flame * 1.5, flame), at, WARM, Enum.Material.Neon)
	return { root = model, parent = parent, shown = false, pivot = model:GetPivot(), phase = phase }
end

-- Coffee and Books get a few clusters of 3-5 candles, hung under the ceiling inside the room.
local function buildCandles(parent: Instance): { Candle }
	local rng = Random.new(MAGIC.Seed)
	local spread, jitter = CANDLE.Spread, CANDLE.HeightJitter
	local candles: { Candle } = {}
	for index, slot in VillageHomesLayout.slots() do
		local base = slot.base + Vector3.new(0, VillageHomesLayout.lift(index), 0)
		for _, room in CANDLE.Rooms do
			for _, spot in if room.Kind == slot.kind then room.Spots else {} do
				for _ = 1, rng:NextInteger(CANDLE.PerClusterMin, CANDLE.PerClusterMax) do
					local home = base
						* CFrame.new(
							spot.X + rng:NextNumber(-spread, spread),
							CANDLE.Height + rng:NextNumber(-jitter, jitter),
							spot.Y + rng:NextNumber(-spread, spread)
						)
					table.insert(candles, buildCandle(parent, home, rng:NextNumber(0, TAU)))
				end
			end
		end
	end
	return candles
end

local function setFade(l: Lantern, fade: number)
	l.fade = fade
	l.glow.Transparency = LANTERN.GlowTransparency + (1 - LANTERN.GlowTransparency) * (1 - fade)
	for _, p in l.frame do
		p.Transparency = 1 - fade
	end
	l.light.Brightness = LANTERN.LightBrightness * fade
end

-- Where a lantern starts its next trip, the same for every player.
local function spawnPoint(index: number, cycle: number): Vector3
	local rng = Random.new(MAGIC.Seed + cycle * LANTERN.Max + index)
	local angle, radius = rng:NextNumber(0, TAU), LANTERN.SpawnRadius * math.sqrt(rng:NextNumber())
	local area = AREAS[index % #AREAS + 1]
	return area + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

-- How many lanterns the sky mood lights at server time `t`.
local function activeCountAt(t: number): number
	local from, to, k = SkyMoods.pick(SKY.Moods, SKY.HoldSeconds, SKY.BlendSeconds, t)
	local darkness = mix(MAGIC.MoodDarkness[from.Name] or 0, MAGIC.MoodDarkness[to.Name] or 0, k)
	return FloatingMagicMath.activeCount(LANTERN.Max, LANTERN.MinShare, darkness)
end

-- A lantern is lit by the count at its trip's server-time start, so every player (late joiners
-- too) agrees, and a falling count never pops one mid-trip.
local function updateLanterns(lanterns: { Lantern }, now: number, view: ViewMath.View)
	for _, l in lanterns do
		local offset = (l.index - 1) / LANTERN.Max
		local cycle, frac = FloatingMagicMath.cycle(now, LANTERN.RiseSeconds, offset)
		if cycle ~= l.cycle then
			local tripStart = (cycle - offset) * LANTERN.RiseSeconds
			l.cycle, l.enabled, l.spawn =
				cycle, l.index <= activeCountAt(tripStart), spawnPoint(l.index, cycle)
		end
		local pos = Vector3.new(
			l.spawn.X + bob(now, l.phase, LANTERN.SwayStuds, LANTERN.SwayHz),
			mix(LANTERN.StartHeight, LANTERN.EndHeight, frac)
				+ bob(now, l.phase + QUARTER, LANTERN.BobStuds, LANTERN.BobHz),
			l.spawn.Z + bob(now, l.phase + QUARTER, LANTERN.SwayStuds, LANTERN.SwayHzZ)
		)
		local near = l.enabled and (pos - view.cframe.Position).Magnitude <= MAGIC.CullDistance
		show(l, near)
		-- Checks where it was last drawn too, or that spot would keep a lantern that has moved on.
		if
			near
			and (
				ViewMath.sees(view, pos, LANTERN.LightRange)
				or ViewMath.sees(view, l.glow.Position, LANTERN.LightRange)
			)
		then
			l.root:PivotTo(CFrame.new(pos))
			local fade = FloatingMagicMath.fade(frac, LANTERN.FadeShare)
			if fade ~= l.fade then
				setFade(l, fade)
			end
		end
	end
end

local function updateFlakes(flakes: { Flake }, now: number, camPos: Vector3)
	for _, f in flakes do
		local pos = f.home
			+ Vector3.new(
				bob(now, f.phase, FLAKE.DriftStuds, FLAKE.DriftHz),
				bob(now, f.phase * 2, FLAKE.BobStuds, FLAKE.DriftHz),
				bob(now, f.phase + QUARTER, FLAKE.DriftStuds, FLAKE.DriftHz)
			)
		local visible = (pos - camPos).Magnitude <= MAGIC.CullDistance
		show(f, visible)
		if visible then
			f.root:PivotTo(
				CFrame.new(pos)
					* CFrame.Angles(
						bob(now, f.phase, FLAKE.TiltRadians, FLAKE.DriftHz),
						now / FLAKE.SpinSeconds * TAU + f.phase,
						bob(now, f.phase + QUARTER, FLAKE.TiltRadians, FLAKE.DriftHz)
					)
			)
		end
	end
end

local function updateCandles(candles: { Candle }, now: number, view: ViewMath.View)
	for _, c in candles do
		local home = c.pivot.Position
		local near = (home - view.cframe.Position).Magnitude <= MAGIC.CullDistance
		show(c, near)
		if near and ViewMath.sees(view, home, CANDLE.LightRange) then
			c.root:PivotTo(
				c.pivot + Vector3.new(0, bob(now, c.phase, CANDLE.BobStuds, CANDLE.BobHz), 0)
			)
		end
	end
end

local function placeWisp(w: Wisp, pos: Vector3)
	w.root:PivotTo(CFrame.new(pos))
	w.trail.Enabled = os.clock() >= w.resumeAt -- no streak across the map after a move
end

-- Lamp wisps go to the nearest lamps in range; a wisp keeps its lamp while that lamp stays wanted.
local function refreshWisps(wisps: { Wisp }, lamps: { Vector3 }, camPos: Vector3)
	local near: { number }, dist: { number } = {}, {}
	for index, at in lamps do
		local d = (at - camPos).Magnitude
		if d <= WISP.Range then
			dist[index] = d
			table.insert(near, index)
		end
	end
	table.sort(near, function(a, b)
		return dist[a] < dist[b]
	end)
	local want: { [number]: boolean } = {}
	for k = 1, math.min(#near, WISP.Cap - WISP.Companions) do
		want[near[k]] = true
	end
	local free: { Wisp } = {}
	for _, w in wisps do
		if not w.companion then
			if w.lamp ~= 0 and want[w.lamp] then
				want[w.lamp] = nil -- already has its wisp
			else
				w.lamp = 0
				show(w, false)
				table.insert(free, w)
			end
		end
	end
	for index in want do
		local w = table.remove(free)
		if not w then
			break
		end
		w.lamp = index
		w.resumeAt = os.clock() + WISP.TrailDelay
		w.trail.Enabled = false
		local color = WISP_COLORS[index % #WISP_COLORS + 1]
		w.part.Color, w.trail.Color = color, ColorSequence.new(color)
		show(w, true)
	end
end

local function updateWisps(wisps: { Wisp }, lamps: { Vector3 }, now: number, root: BasePart?)
	local companions = 0
	for _, w in wisps do
		if w.companion then
			companions += 1
			show(w, root ~= nil)
			if root then
				local a = now * WISP.CompanionSpeed + companions * TAU / WISP.Companions
				placeWisp(
					w,
					root.Position
						+ Vector3.new(
							math.cos(a) * WISP.CompanionRadius,
							WISP.CompanionHeight + bob(now, companions, WISP.BobStuds, WISP.BobHz),
							math.sin(a) * WISP.CompanionRadius
						)
				)
			end
		elseif w.lamp ~= 0 then
			local a = now * WISP.OrbitSpeed + w.lamp * GOLDEN_ANGLE
			placeWisp(
				w,
				lamps[w.lamp]
					+ Vector3.new(
						math.cos(a) * WISP.OrbitRadius,
						bob(now, w.lamp, WISP.BobStuds, WISP.BobHz),
						math.sin(a) * WISP.OrbitRadius
					)
			)
		end
	end
end

-- `lampTops` are the glowing tops of the candy-cane lamps; the wisps circle them. Build this
-- after VillageHomes, so the shops' ground-snap lifts are known.
function FloatingMagic.start(decorFolder: Folder, lampTops: { Vector3 })
	local folder = Instance.new("Folder")
	folder.Name = "FloatingMagic"
	folder.Parent = decorFolder

	local lanterns: { Lantern } = {}
	for index = 1, LANTERN.Max do
		table.insert(lanterns, buildLantern(folder, index))
	end
	local wisps: { Wisp } = {}
	for k = 1, WISP.Cap do
		table.insert(wisps, buildWisp(folder, k <= WISP.Companions))
	end
	local flakes: { Flake } = {}
	for k, home in FLAKE.Spots do
		table.insert(flakes, buildFlake(folder, home, k * GOLDEN_ANGLE))
	end
	local candles = buildCandles(folder)

	local player = Players.LocalPlayer
	local refreshIn = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local camPos, now = camera.CFrame.Position, workspace:GetServerTimeNow()
		local view = ViewMath.of(camera)
		updateCandles(candles, now, view)
		updateLanterns(lanterns, now, view)
		updateFlakes(flakes, now, camPos)
		refreshIn -= dt
		if refreshIn <= 0 then
			refreshIn = WISP.RefreshSeconds
			refreshWisps(wisps, lampTops, camPos)
		end
		-- IndoorAmbience sets "Indoors": the companion wisps stay outside, the rest keep moving.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local indoors = player:GetAttribute("Indoors") == true
		updateWisps(
			wisps,
			lampTops,
			now,
			if not indoors and root and root:IsA("BasePart") then root else nil
		)
	end)

	-- Hidden pool items sit unparented, so destroying the folder alone would leak them.
	folder.Destroying:Connect(function()
		connection:Disconnect()
		for _, pool: { any } in { lanterns, wisps, flakes, candles } do
			for _, item: Item in pool do
				item.root:Destroy()
			end
		end
	end)
end

return FloatingMagic
