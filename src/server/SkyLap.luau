--!strict
-- Sky Lap: a ring of gates around the plaza. Fly through them in order for a lap time.
-- No coins. The server is the only clock. shortcut: best time is this session only;
-- save it on the profile when a save field is worth adding.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SkyLap = {}

local RADIUS = 78
local GATE_COUNT = 8
local HEIGHTS = { 16, 26, 38, 48, 40, 30, 22, 14 }
local LAP_LIMIT = 40
local BOOST = 86
local LIFT = 24
local SPEED = 36
local TAG = "SkyGate"

local CENTER = Vector3.new(0, 0, 0)

type Run = { nextGate: number, started: number, walkSpeed: number }
local runs: { [Player]: Run } = {}
local gates: { BasePart } = {}
local bestLabel: TextLabel? = nil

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
	gate.Material = Enum.Material.Neon
	gate.Color = Color3.fromHSV((index - 1) / GATE_COUNT, 0.55, 1)
	gate.Transparency = 0.35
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

-- The server flies the character for a scored lap, so a client cannot teleport the clock.
local function boost(player: Player, gate: BasePart)
	local character = player.Character
	if character and character:GetAttribute("Flopping") == true then
		return
	end
	local root, humanoid = rootOf(player)
	if not root or not humanoid then
		return
	end
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	root.AssemblyLinearVelocity = gate.CFrame.LookVector * BOOST + Vector3.yAxis * LIFT
	humanoid.WalkSpeed = SPEED
end

local function release(player: Player)
	local run = runs[player]
	local root, humanoid = rootOf(player)
	if humanoid and run then
		humanoid.WalkSpeed = run.walkSpeed
	end
	if root then
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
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
			title.Font = Enum.Font.GothamBold
			title.TextScaled = true
			title.TextColor3 = Color3.new(1, 1, 1)
			title.Text = "SKY LAP"
			title.Parent = gui
			local best = Instance.new("TextLabel")
			best.Name = "Best"
			best.Position = UDim2.fromScale(0, 0.5)
			best.Size = UDim2.fromScale(1, 0.5)
			best.BackgroundTransparency = 1
			best.Font = Enum.Font.GothamBold
			best.TextScaled = true
			best.TextColor3 = Color3.fromRGB(255, 230, 80)
			best.Text = "Fly the rings. Beat the time."
			best.Parent = gui
			bestLabel = best
		end
	end
	model.Parent = parent
end

local function finish(player: Player, started: number)
	local lap = os.clock() - started
	release(player)
	runs[player] = nil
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
	local now = os.clock()
	local run = runs[player]
	if not run then
		if index == 1 then
			local _, humanoid = rootOf(player)
			runs[player] = {
				nextGate = 2,
				started = now,
				walkSpeed = if humanoid then humanoid.WalkSpeed else 16,
			}
			local startGate = gates[1]
			if startGate then
				boost(player, startGate)
			end
		end
		return
	end
	if now - run.started > LAP_LIMIT then
		release(player)
		runs[player] = nil
		if index == 1 then
			onGate(player, 1)
		end
		return
	end
	if index ~= run.nextGate then
		return
	end
	if run.nextGate == 1 then
		finish(player, run.started)
		return
	end
	run.nextGate = if run.nextGate == GATE_COUNT then 1 else run.nextGate + 1
	local next = gates[index]
	if next then
		boost(player, next)
	end
end

function SkyLap.Init()
	local map = workspace:FindFirstChild("Map")
	buildCourse(map or workspace)

	local occupied: { [Player]: number? } = {}
	RunService.Heartbeat:Connect(function()
		for _, player in Players:GetPlayers() do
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
		occupied[player] = nil
	end)
end

return SkyLap
