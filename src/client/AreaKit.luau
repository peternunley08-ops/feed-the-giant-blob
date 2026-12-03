--!strict
-- Building kit for the home map areas (issue #337): a ground-snapped floor, parts placed in
-- area space (y = 0 is the floor top, -Z faces the plaza), blob characters and a picture sign.
-- Cosmetic only: the server's prompt (HomeAreas.luau) decides every reward.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BlobmasParts = require(script.Parent.BlobmasParts)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local UiStyle = require(script.Parent.UiStyle)
local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local HomeAreasLayout = require(ReplicatedStorage.Shared.HomeAreasLayout)

local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local UPRIGHT = BlobmasParts.UPRIGHT
local FLOOR = 0.6 -- floor top above the highest ground point
local EYE = BlobmasParts.COAL
local HOP = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)

local AreaKit = {}

-- Gloopstar: one shard per hub area, lit for this session only (no save data).
local SHARD_DIM = Color3.fromRGB(190, 205, 235) -- pale ice glow until lit
local SHARD_DIM_TRANSPARENCY = 0.2
local SHARD_GOLD = Color3.fromRGB(255, 205, 70)
local SHARD_LIGHT = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHARD_PULSE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
local FOUNTAIN_ID = "GooFountain" -- the shard that pulses once when all are lit
local HUB_IDS: { string } = {}
for _, area in Config.HomeAreas.List do
	if (area :: any).Shard == true then
		table.insert(HUB_IDS, area.Id)
	end
end
local shards: { [string]: Part } = {}
local lit: { [string]: boolean } = {}
local celebrated = false

export type Kit = {
	area: HomeAreasLayout.Area,
	box: (size: Vector3, at: CFrame, color: Color3, material: Enum.Material?) -> Part,
	ball: (size: Vector3, at: CFrame, color: Color3, material: Enum.Material?) -> Part,
	cyl: (
		height: number,
		width: number,
		at: CFrame,
		color: Color3,
		material: Enum.Material?
	) -> Part,
	blob: (at: CFrame, size: number, color: Color3) -> { Part },
	sign: (at: CFrame) -> (),
	fingerpost: () -> (),
	shard: () -> (),
	floor: (color: Color3, material: Enum.Material?) -> Part,
	hop: (parts: { Part }, height: number) -> (),
	onUse: (fn: () -> ()) -> (),
}

-- Pulses the Fountain's shard once when every hub is lit (no tween under Reduced Motion).
local function celebrate()
	local star = shards[FOUNTAIN_ID]
	if not star or PopImpact.ReducedMotion() then
		return
	end
	TweenService:Create(star, SHARD_PULSE, { Size = star.Size * 1.5 }):Play()
end

-- Lights this area's shard for the session; the last hub to light runs celebrate() once.
local function lightShard(areaId: string)
	local star = shards[areaId]
	if not star or lit[areaId] then
		return
	end
	lit[areaId] = true
	if PopImpact.ReducedMotion() then
		star.Color, star.Transparency = SHARD_GOLD, 0
	else
		TweenService:Create(star, SHARD_LIGHT, { Color = SHARD_GOLD, Transparency = 0 }):Play()
	end
	if not celebrated and AreaKit.AllLit(lit, HUB_IDS) then
		celebrated = true
		celebrate()
	end
end

-- Gives a board the SurfaceGui that signText writes into.
local function pictureGui(board: Part)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- -Z, toward the plaza
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
end

local function signText(board: Part, text: string, top: number, height: number)
	local gui = board:FindFirstChildOfClass("SurfaceGui")
	assert(gui, "sign board has a SurfaceGui")
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = UDim2.fromScale(0.05, top), UDim2.fromScale(0.9, height)
	label.Font, label.Text, label.TextScaled = UiStyle.Font, text, true
	label.TextColor3 = Color3.fromRGB(60, 45, 80)
	label.Parent = gui
end

-- `surfaces` are the ground parts (Terrain, Map.Ground) the floor snaps onto.
function AreaKit.new(area: HomeAreasLayout.Area, folder: Instance, surfaces: { Instance }): Kit
	local model = Instance.new("Model")
	model.Name = area.Id
	local b = BlobmasParts.makeBuilder(model)
	local points = HomeAreasLayout.rim(area, 8)
	table.insert(points, HomeAreasLayout.center(area))
	local groundY, skirt = GroundSnap.fit(GroundSnap.sample(points, surfaces))
	local origin = HomeAreasLayout.baseCFrame(area)
	local base = origin + Vector3.new(0, groundY + FLOOR, 0)

	local kit = {} :: Kit
	kit.area = area
	function kit.box(size, at, color, material)
		return b.part(Block, size, base * at, color, material)
	end
	function kit.ball(size, at, color, material)
		return b.part(Ball, size, base * at, color, material)
	end
	-- Upright cylinder standing on `at` (its bottom sits at at's Y).
	function kit.cyl(height, width, at, color, material)
		return b.part(
			Cylinder,
			Vector3.new(height, width, width),
			base * at * CFrame.new(0, height / 2, 0) * UPRIGHT,
			color,
			material
		)
	end
	function kit.floor(color, material)
		local depth = FLOOR + skirt + 0.2 -- skirt reaches the lowest ground point
		local floor = kit.cyl(depth, area.Radius * 2, CFrame.new(0, -depth, 0), color, material)
		floor.CanCollide = true -- walkable, so feet don't sink into it
		return floor
	end
	-- A round blob character with two eyes looking at the plaza; returns all its parts.
	function kit.blob(at, size, color)
		local body = kit.ball(
			Vector3.new(size, size * 0.85, size),
			at * CFrame.new(0, size * 0.42, 0),
			color
		)
		local parts = { body }
		for _, x in { -0.18, 0.18 } do
			local eye = kit.ball(
				Vector3.one * size * 0.16,
				at * CFrame.new(x * size, size * 0.55, -size * 0.4),
				EYE
			)
			table.insert(parts, eye)
		end
		return parts
	end
	local signAt: CFrame? = nil -- where kit.sign stood; kit.fingerpost sits beside it
	-- Picture sign: big icon + area name, on two posts, facing the plaza.
	function kit.sign(at)
		signAt = at
		for _, x in { -3.4, 3.4 } do
			kit.cyl(6, 0.5, at * CFrame.new(x, 0, 0.3), BlobmasParts.TRUNK)
		end
		local board =
			kit.box(Vector3.new(8, 4.6, 0.4), at * CFrame.new(0, 5.6, 0), BlobmasParts.WHITE)
		pictureGui(board)
		signText(board, area.Icon, 0.04, 0.58)
		signText(board, area.Name, 0.64, 0.32)
	end
	-- Fingerpost (call after kit.sign): a pole beside the sign with one arm per other area,
	-- each naming that area and pointing at it.
	function kit.fingerpost()
		assert(signAt, "fingerpost goes after sign")
		local pole = signAt * CFrame.new(9, 0, 2)
		kit.cyl(7, 0.5, pole, BlobmasParts.TRUNK)
		local arm = 0
		for _, other in Config.HomeAreas.List do
			if other ~= area and (other :: any).Shard == true then -- only the hub areas
				arm += 1
				local angle = math.rad(HomeAreasLayout.bearing(area, other))
				local dir =
					origin:VectorToObjectSpace(Vector3.new(math.sin(angle), 0, math.cos(angle)))
				local facing = Vector3.new(0, 1, 0):Cross(dir) -- the arm's text side
				if facing.Z > 0 then -- turn it toward the plaza, like the sign
					facing = -facing
				end
				local height = 3.2 + (arm - 1) * 2.0 -- arms stack so they don't overlap
				local tip = pole.Position + Vector3.new(0, height, 0) + dir * 2.2
				local board = kit.box(
					Vector3.new(5.4, 1.7, 0.3),
					CFrame.lookAt(tip, tip + facing),
					BlobmasParts.WHITE
				)
				pictureGui(board)
				signText(board, other.Icon .. " " .. other.Name, 0.1, 0.8)
			end
		end
	end
	-- Gloopstar shard (call after kit.fingerpost): a small post by the sign, dim until lit.
	function kit.shard()
		assert(signAt, "shard goes after sign")
		local at = signAt * CFrame.new(-5, 0, 2) -- the sign's other side from the fingerpost
		kit.cyl(3, 0.3, at, BlobmasParts.TRUNK)
		local star = kit.box(
			Vector3.new(2.4, 2.4, 0.3),
			at * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, 0, math.rad(45)), -- a diamond
			SHARD_DIM,
			Enum.Material.Neon
		)
		star.Transparency = SHARD_DIM_TRANSPARENCY
		shards[area.Id] = star
	end
	-- A quick up-and-back bounce; skipped under Reduced Motion.
	local hopping = false -- a second use mid-bounce would leave parts off their spots
	function kit.hop(parts, height)
		if hopping or PopImpact.ReducedMotion() then
			return
		end
		hopping = true
		task.delay(HOP.Time * 2, function()
			hopping = false
		end)
		for _, part in parts do
			TweenService:Create(part, HOP, { CFrame = part.CFrame + Vector3.new(0, height, 0) })
				:Play()
		end
	end
	-- Runs on this player's own use of the area's prompt (a cosmetic reaction only).
	function kit.onUse(fn)
		ProximityPromptService.PromptTriggered:Connect(function(prompt)
			local anchor = prompt.Parent
			if
				anchor
				and anchor.Name == area.Name
				and anchor.Parent
				and anchor.Parent.Name == "HomeAreaPrompts"
			then
				lightShard(area.Id)
				fn()
			end
		end)
	end

	model.Parent = folder
	return kit
end

-- True once every hub id is lit (false for an empty hub list, so nothing fires early).
function AreaKit.AllLit(litAreas: { [string]: boolean }, hubIds: { string }): boolean
	if #hubIds == 0 then
		return false
	end
	for _, id in hubIds do
		if litAreas[id] ~= true then
			return false
		end
	end
	return true
end

return table.freeze(AreaKit)
