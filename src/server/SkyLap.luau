--!strict
-- Sky Lap: a ring of gates around the plaza. Walk into the start gate and the server
-- flies you through the rest in order for a lap time.
-- No coins. The server is the only clock. shortcut: best time is this session only;
-- save it on the profile when a save field is worth adding.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local SkyLapMath = require(ReplicatedStorage.Shared.SkyLapMath)

local SkyLap = {}

local RADIUS = 78
local GATE_COUNT = 8
-- Gate 1 sits on the ground (y 0-12) so players can walk in without a jump.
local HEIGHTS = { 6, 26, 38, 48, 40, 30, 22, 14 }
local LAP_LIMIT = 40
local FLY = 60
local SPEED = 36
local TAG = "SkyGate"
local ARCH = Config.SkyLap

local CENTER = Vector3.new(0, 0, 0)

type Flight = { root: BasePart, walkSpeed: number }
type Run = Flight & { nextGate: number, started: number }
type Pending = Flight & { frame: number }
local runs: { [Player]: Run } = {}
local pending: { [Player]: Pending } = {}
local gates: { BasePart } = {}
local bestLabel: TextLabel? = nil
local frame = 0

local function formatTime(seconds: number): string
	local tenths = math.floor(seconds * 10 + 0.5)
	return string.format("%d.%d", math.floor(tenths / 10), tenths % 10)
end

local function noteBest(player: Player, seconds: number)
	if not bestLabel then
		return
	end
	local name = if player.DisplayName ~= "" then player.DisplayName else player.Name
	bestLabel.Text = string.format("Best %ss  %s", formatTime(seconds), name)
end

local function archPiece(
	gate: BasePart,
	shape: Enum.PartType,
	size: Vector3,
	at: CFrame,
	color: Color3
)
	local piece = Instance.new("Part")
	piece.Name = "Arch"
	piece.Shape = shape
	piece.Size = size
	piece.CFrame = gate.CFrame * at
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Material = Enum.Material.SmoothPlastic
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Color = color
	piece.Parent = gate
end

-- Half circle over the opening (top flush with the hitbox top), legs down to its bottom.
local function addArch(gate: BasePart, color: Color3)
	local tube, count = ARCH.ArchTube, ARCH.ArchSegments
	local layout = SkyLapMath.archLayout(gate.Size.X, gate.Size.Y, count)
	local step = math.pi / count
	for k = 0, count do
		local a = layout.joints[k + 1]
		archPiece(gate, Enum.PartType.Ball, Vector3.one * tube * 1.15, CFrame.new(a), color)
		if k < count then
			local b = layout.joints[k + 2]
			local length = (b - a).Magnitude
			local stripe = if k % 2 == 0 then color else ARCH.ArchStripe
			local cf = CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, (k + 0.5) * step + math.pi / 2)
			archPiece(gate, Enum.PartType.Cylinder, Vector3.new(length, tube, tube), cf, stripe)
		end
	end
	for _, side in { -1, 1 } do
		local x = side * layout.radius
		if layout.legHeight > 0 then
			local leg = CFrame.new(x, layout.centerY - layout.legHeight / 2, 0)
				* CFrame.Angles(0, 0, math.pi / 2)
			archPiece(
				gate,
				Enum.PartType.Cylinder,
				Vector3.new(layout.legHeight, tube, tube),
				leg,
				color
			)
		end
		local foot = CFrame.new(x, -gate.Size.Y / 2, 0)
		archPiece(gate, Enum.PartType.Ball, Vector3.one * tube * 1.6, foot, ARCH.ArchStripe)
	end
end

local function makeGate(index: number, angle: number, height: number): BasePart
	local position = CENTER
		+ Vector3.new(math.sin(angle) * RADIUS, height, math.cos(angle) * RADIUS)
	local tangent = Vector3.new(math.cos(angle), 0, -math.sin(angle))
	local gate = Instance.new("Part")
	gate.Name = "SkyGate" .. index
	gate.Size = Vector3.new(18, 12, 3)
	gate.CFrame = CFrame.lookAt(position, position + tangent)
	gate.Anchored = true
	gate.CanCollide = false
	gate.CanQuery = false
	gate.CanTouch = true
	-- Invisible trigger box; a candy arch (two-colour striped half circle on round legs) marks it.
	gate.Transparency = 1
	addArch(gate, ARCH.ArchColors[(index - 1) % #ARCH.ArchColors + 1])
	gate:SetAttribute("Index", index)
	CollectionService:AddTag(gate, TAG)
	gates[index] = gate
	return gate
end

local function inside(gate: BasePart, world: Vector3): boolean
	local localPos = gate.CFrame:PointToObjectSpace(world)
	local half = gate.Size / 2
	return math.abs(localPos.X) <= half.X
		and math.abs(localPos.Y) <= half.Y
		and math.abs(localPos.Z) <= half.Z
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function serverOwns(root: BasePart): boolean
	local ok, owner = pcall(function()
		return root:GetNetworkOwner()
	end)
	return ok and owner == nil
end

local function flopping(player: Player): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Flopping") == true
end

-- Give the root back only if it is the one this flight started on.
local function releaseRoot(player: Player, flight: Flight)
	local root = flight.root
	if not root.Parent then
		return
	end
	local humanoid = root.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = flight.walkSpeed
	end
	pcall(function()
		root:SetNetworkOwner(player)
	end)
end

local function release(player: Player)
	local run = runs[player]
	if run then
		releaseRoot(player, run)
	end
	local armed = pending[player]
	if armed then
		releaseRoot(player, armed)
	end
end

-- Take ownership without boosting. The boost waits until the next physics step
-- so the character is still inside the start ring when the clock begins.
local function claim(player: Player): Flight?
	if flopping(player) then
		return nil
	end
	local root, humanoid = rootOf(player)
	if not root or not humanoid then
		return nil
	end
	local walkSpeed = humanoid.WalkSpeed
	local ok = pcall(function()
		root:SetNetworkOwner(nil)
	end)
	if not ok or not serverOwns(root) then
		return nil
	end
	return { root = root, walkSpeed = walkSpeed }
end

-- True only when this exact root is alive and the server still owns it.
local function sameFlight(player: Player, flight: Flight): boolean
	local root, humanoid = rootOf(player)
	return root == flight.root and humanoid ~= nil and serverOwns(root)
end

local function aim(root: BasePart, target: BasePart)
	local offset = target.Position - root.Position
	if offset.Magnitude > 0.1 then
		root.AssemblyLinearVelocity = offset.Unit * FLY
	end
end

-- Re-checks ownership and points the flight at the next gate.
local function boost(player: Player, flight: Flight, target: BasePart): boolean
	if flopping(player) or not sameFlight(player, flight) then
		return false
	end
	local _, humanoid = rootOf(player)
	if not humanoid then
		return false
	end
	local ok = pcall(function()
		flight.root:SetNetworkOwner(nil)
	end)
	if not ok or not serverOwns(flight.root) then
		return false
	end
	aim(flight.root, target)
	humanoid.WalkSpeed = SPEED
	return true
end

-- Simple-bold look: one rounded font, thick ink outline so it reads on any sky.
local function outline(label: TextLabel)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("2B1D4A")
	stroke.Thickness = 3
	stroke.Parent = label
end

local function buildCourse(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "SkyLap"
	for index = 1, GATE_COUNT do
		local angle = (index - 1) * (math.pi * 2 / GATE_COUNT)
		local gate = makeGate(index, angle, HEIGHTS[index])
		gate.Parent = model
		if index == 1 then
			local gui = Instance.new("BillboardGui")
			gui.Name = "SkySign"
			gui.Size = UDim2.fromOffset(220, 70)
			gui.StudsOffsetWorldSpace = Vector3.yAxis * 9
			gui.AlwaysOnTop = true
			gui.MaxDistance = 400
			gui.Parent = gate
			local title = Instance.new("TextLabel")
			title.Size = UDim2.fromScale(1, 0.5)
			title.BackgroundTransparency = 1
			title.Font = Enum.Font.FredokaOne
			outline(title)
			title.TextScaled = true
			title.TextColor3 = Color3.new(1, 1, 1)
			title.Text = "SKY LAP"
			title.Parent = gui
			local best = Instance.new("TextLabel")
			best.Name = "Best"
			best.Position = UDim2.fromScale(0, 0.5)
			best.Size = UDim2.fromScale(1, 0.5)
			best.BackgroundTransparency = 1
			best.Font = Enum.Font.FredokaOne
			outline(best)
			best.TextScaled = true
			best.TextColor3 = Color3.fromRGB(255, 230, 80)
			best.Text = "Fly the rings. Beat the time."
			best.Parent = gui
			bestLabel = best
		end
	end
	model.Parent = parent
end

local function endRun(player: Player, run: Run)
	releaseRoot(player, run)
	runs[player] = nil
	player:SetAttribute("SkyLapActive", nil)
end

local function finish(player: Player, started: number)
	local lap = os.clock() - started
	release(player)
	runs[player] = nil
	player:SetAttribute("SkyLapActive", nil)
	if lap <= 0 or lap > LAP_LIMIT then
		return
	end
	player:SetAttribute("SkyLapLast", lap)
	local best = player:GetAttribute("SkyLapBest")
	if typeof(best) ~= "number" or lap < best then
		player:SetAttribute("SkyLapBest", lap)
		player:SetAttribute("SkyLapCheer", workspace:GetServerTimeNow())
		noteBest(player, lap)
	end
end

local function onGate(player: Player, index: number)
	local run = runs[player]
	if not run then
		if index ~= 1 or pending[player] then
			return
		end
		local startGate = gates[1]
		local flight = if startGate then claim(player) else nil
		if flight then
			-- The clock starts on a later heartbeat, after ownership is confirmed.
			pending[player] = { root = flight.root, walkSpeed = flight.walkSpeed, frame = frame }
		end
		return
	end
	if not sameFlight(player, run) then
		endRun(player, run)
		return
	end
	if index ~= run.nextGate then
		return
	end
	if run.nextGate == 1 then
		finish(player, run.started)
		return
	end
	local nextGate = if index == GATE_COUNT then 1 else index + 1
	local target = gates[nextGate]
	if not target or not boost(player, run, target) then
		endRun(player, run)
		return
	end
	run.nextGate = nextGate
end

-- True while a lap is armed or running, so other systems (world travel) leave the character alone.
function SkyLap.IsBusy(player: Player): boolean
	return pending[player] ~= nil or runs[player] ~= nil
end

function SkyLap.Init()
	local map = workspace:FindFirstChild("Map")
	buildCourse(map or workspace)

	local occupied: { [Player]: number? } = {}
	RunService.Heartbeat:Connect(function()
		frame += 1
		for _, player in Players:GetPlayers() do
			local armed = pending[player]
			if armed and armed.frame ~= frame then
				local startGate = gates[1]
				local firstTarget = gates[2]
				local confirmed = startGate
					and firstTarget
					and sameFlight(player, armed)
					and inside(startGate, armed.root.Position)
					and boost(player, armed, firstTarget)
				pending[player] = nil
				if confirmed then
					runs[player] = {
						root = armed.root,
						walkSpeed = armed.walkSpeed,
						nextGate = 2,
						started = os.clock(),
					}
					player:SetAttribute("SkyLapActive", true)
				else
					releaseRoot(player, armed)
				end
			end

			local run = runs[player]
			local restart = false
			if run and os.clock() - run.started > LAP_LIMIT then
				local root = rootOf(player)
				local startGate = gates[1]
				restart = root == run.root and startGate ~= nil and inside(startGate, root.Position)
				endRun(player, run)
			elseif run and (flopping(player) or not sameFlight(player, run)) then
				endRun(player, run)
			end
			if restart then
				occupied[player] = nil
			end
			-- Steer every step so gravity never drops the flight short of the next gate.
			local flying = runs[player]
			local target = flying and gates[flying.nextGate]
			if flying and target then
				aim(flying.root, target)
			end

			local root = rootOf(player)
			if not root then
				continue
			end
			local found: number? = nil
			for index, gate in gates do
				if inside(gate, root.Position) then
					found = index
					break
				end
			end
			if found == occupied[player] then
				continue
			end
			occupied[player] = found
			if found then
				onGate(player, found)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		release(player)
		runs[player] = nil
		pending[player] = nil
		occupied[player] = nil
	end)
end

return SkyLap
