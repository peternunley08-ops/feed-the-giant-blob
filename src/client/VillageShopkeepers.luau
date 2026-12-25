--!strict
-- One friendly blocky shopkeeper behind each village shop counter (issue #238). Client-only and
-- cosmetic: idle sway, a wave and a short preset speech bubble when a player walks in. Every
-- part is anchored, non-colliding and non-queryable, so it never blocks Treats (#230) prompts or
-- the shop props (#231). Posed by CFrame; there is no Humanoid.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local VillageShopkeepersMath = require(ReplicatedStorage.Shared.VillageShopkeepersMath)
local VillageShopsMath = require(ReplicatedStorage.Shared.VillageShopsMath)
local ViewMath = require(ReplicatedStorage.Shared.ViewMath)
local BlobmasParts = require(script.Parent.BlobmasParts)

local K = Config.Season.Shopkeepers
local F = VillageHomesLayout.FLOOR
local v3, cf = Vector3.new, CFrame.new
local Block, Ball = BlobmasParts.Block, BlobmasParts.Ball
local WHITE, COAL = BlobmasParts.WHITE, BlobmasParts.COAL

local SKIN = Color3.fromRGB(255, 214, 178)
local PANTS = Color3.fromRGB(70, 80, 120)
local CHEEK = Color3.fromRGB(255, 165, 190)
local HEAD = cf(0, 5.3, 0) -- the head's offset from the keeper's feet
local SHOULDER = cf(1.28, 4.5, 0) -- the waving arm's pivot, same frame
local FACE_Z = -0.72 -- keepers face -Z, toward the shop door

type Look = {
	Kind: string,
	Apron: Color3,
	Hat: Color3,
	Crown: number,
	Lines: { string },
}
type Piece = { part: Part, offset: CFrame }
type Keeper = {
	kind: string,
	base: CFrame, -- world CFrame at the keeper's feet, facing the door
	focus: Vector3,
	phase: number,
	body: { Piece },
	arm: { Piece }, -- offsets are relative to the shoulder pivot
	gui: BillboardGui,
	label: TextLabel,
	lines: { string },
	lineIndex: number,
	near: boolean,
	live: boolean,
	waveStart: number,
	bubbleUntil: number,
	nextBubbleAt: number,
}

local VillageShopkeepers = {}

local function makeBubble(head: Part): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset = K.BubbleSize, v3(0, K.BubbleLift, 0)
	gui.MaxDistance, gui.LightInfluence, gui.Active, gui.Enabled = K.CullDistance, 0, false, false
	gui.AlwaysOnTop = true -- the toy shelf sits between the camera and the head
	gui.Parent = head
	local frame = Instance.new("Frame")
	frame.Size, frame.BackgroundColor3 = UDim2.fromScale(1, 1), WHITE
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = COAL, 2
	stroke.Parent = frame
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4)
	label.BackgroundTransparency, label.TextColor3 = 1, COAL
	label.Font, label.TextScaled, label.TextWrapped = Enum.Font.FredokaOne, true, true
	label.Parent = frame
	return gui, label
end

local function buildKeeper(B: BlobmasParts.Builder, base: CFrame, look: Look, index: number): Keeper
	local body: { Piece } = {}
	local arm: { Piece } = {}
	-- Pieces are created at their rest pose; pose() moves them every frame from the same offsets.
	local function add(
		list: { Piece },
		pivot: CFrame,
		shape: Enum.PartType,
		size: Vector3,
		offset: CFrame,
		color: Color3
	): Part
		local part = B.part(shape, size, pivot * offset, color)
		table.insert(list, { part = part, offset = offset })
		return part
	end
	for _, s in { -1, 1 } do
		add(body, base, Block, v3(0.75, 2.2, 0.85), cf(s * 0.5, 1.1, 0), PANTS)
	end
	add(body, base, Block, v3(2, 2.4, 1.2), cf(0, 3.4, 0), WHITE)
	add(body, base, Block, v3(1.6, 1.8, 0.12), cf(0, 3.15, -0.66), look.Apron)
	add(body, base, Block, v3(0.55, 2, 0.6), cf(-1.28, 3.5, 0), look.Apron)
	add(body, base, Ball, Vector3.one * 0.62, cf(-1.28, 2.3, 0), SKIN)
	local head = add(body, base, Block, Vector3.one * 1.4, HEAD, SKIN)
	for _, s in { -1, 1 } do
		add(body, base, Block, v3(0.16, 0.24, 0.06), HEAD * cf(s * 0.32, 0.12, FACE_Z), COAL)
		add(body, base, Block, v3(0.22, 0.14, 0.05), HEAD * cf(s * 0.5, -0.12, FACE_Z), CHEEK)
	end
	add(body, base, Block, v3(0.5, 0.09, 0.06), HEAD * cf(0, -0.25, FACE_Z), COAL)
	add(body, base, Block, v3(1.7, 0.18, 1.7), HEAD * cf(0, 0.78, 0), look.Hat)
	add(
		body,
		base,
		Block,
		v3(1.2, look.Crown, 1.2),
		HEAD * cf(0, 0.87 + look.Crown / 2, 0),
		look.Hat
	)
	add(arm, base * SHOULDER, Block, v3(0.55, 2, 0.6), cf(0, -1, 0), look.Apron)
	add(arm, base * SHOULDER, Ball, Vector3.one * 0.62, cf(0, -2.15, 0), SKIN)

	local gui, label = makeBubble(head)
	return {
		kind = look.Kind,
		base = base,
		focus = (base * cf(0, 3.5, 0)).Position,
		phase = index * 1.7,
		body = body,
		arm = arm,
		gui = gui,
		label = label,
		lines = look.Lines,
		lineIndex = 1,
		near = false,
		live = false,
		waveStart = -math.huge,
		bubbleUntil = 0,
		nextBubbleAt = 0,
	}
end

local function pose(k: Keeper, now: number)
	local s = VillageShopkeepersMath.sway(now, k.phase, K.SwayHz)
	local root = k.base
		* cf(0, (s + 1) / 2 * K.SwayBobStuds, 0)
		* CFrame.Angles(0, s * math.rad(K.SwayYawDeg), 0)
	for _, p in k.body do
		p.part.CFrame = root * p.offset
	end
	local angle = VillageShopkeepersMath.waveAngle(
		now - k.waveStart,
		K.WaveSeconds,
		K.WaveSwings,
		math.rad(K.WaveRaiseDeg),
		math.rad(K.WaveSwingDeg)
	)
	local shoulder = root * SHOULDER * CFrame.Angles(0, 0, angle)
	for _, p in k.arm do
		p.part.CFrame = shoulder * p.offset
	end
end

local function step(keepers: { Keeper })
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos, now, view = cam.CFrame.Position, os.clock(), ViewMath.of(cam)
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local pos: Vector3? = if hrp and hrp:IsA("BasePart") then hrp.Position else nil
	local room = if pos then VillageHomesLayout.inside(pos) else nil -- one scan for all keepers
	for _, k in keepers do
		if not VillageShopsMath.withinDistance(camPos, k.focus, K.CullDistance) then
			if k.live then
				k.live, k.near, k.gui.Enabled = false, false, false
			end
			continue
		end
		k.live = true
		local nearNow = pos ~= nil
			and room ~= nil
			and room.kind == k.kind
			and VillageShopkeepersMath.nearState(
				k.near,
				(pos - k.focus).Magnitude,
				K.NearDistance,
				K.LeaveDistance
			)
		if nearNow and not k.near then
			k.waveStart = now
			if now >= k.nextBubbleAt then
				k.label.Text = k.lines[k.lineIndex]
				k.lineIndex = VillageShopkeepersMath.nextLine(k.lineIndex, #k.lines)
				k.gui.Enabled, k.bubbleUntil = true, now + K.BubbleSeconds
				k.nextBubbleAt = now + K.BubbleCooldown
			end
		end
		k.near = nearNow
		if k.gui.Enabled and now >= k.bubbleUntil then
			k.gui.Enabled = false
		end
		if ViewMath.sees(view, k.focus, 5) then
			pose(k, now)
		end
	end
end

function VillageShopkeepers.start(decorFolder: Folder)
	if not Config.Season.Christmas or decorFolder:FindFirstChild("VillageShopkeepers") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "VillageShopkeepers", decorFolder

	local slots = VillageHomesLayout.slots()
	local decorated: { [Instance]: boolean } = {}
	local keepers: { Keeper } = {}
	local conns: { RBXScriptConnection } = {}

	local function onBuilding(inst: Instance)
		if not inst:IsA("Model") or decorated[inst] or not inst:IsDescendantOf(decorFolder) then
			return
		end
		local counter = VillageHomesLayout.COUNTERS[inst.Name]
		if not counter then
			return -- no counter in this building (Books, homes): nobody to stand behind it
		end
		for index, look in K.Looks do
			if look.Kind ~= inst.Name then
				continue
			end
			local slotIndex =
				VillageHomesLayout.slotIndexNear(look.Kind, inst:GetBoundingBox().Position)
			if not slotIndex then
				return
			end
			decorated[inst] = true
			local room = slots[slotIndex].base + v3(0, VillageHomesLayout.lift(slotIndex), 0)
			local spot = VillageShopkeepersMath.standSpot(counter, K.Behind)
			local sub = Instance.new("Folder")
			sub.Name, sub.Parent = look.Kind .. "Keeper", folder
			local keeper = buildKeeper(
				BlobmasParts.makeBuilder(sub),
				room * cf(spot.X, F, spot.Z),
				look,
				index
			)
			table.insert(keepers, keeper)
			pose(keeper, os.clock())
			return
		end
	end

	for _, inst in CollectionService:GetTagged("VillageBuilding") do
		onBuilding(inst)
	end
	table.insert(
		conns,
		CollectionService:GetInstanceAddedSignal("VillageBuilding"):Connect(onBuilding)
	)
	table.insert(
		conns,
		RunService.Heartbeat:Connect(function()
			step(keepers)
		end)
	)

	local cleaned = false
	local function teardown()
		if cleaned then
			return
		end
		cleaned = true
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
	end
	table.insert(conns, folder.Destroying:Connect(teardown))
	table.insert(conns, decorFolder.Destroying:Connect(teardown))
	table.insert(
		conns,
		folder.AncestryChanged:Connect(function()
			if not folder:IsDescendantOf(game) then
				teardown()
			end
		end)
	)
end

return VillageShopkeepers
