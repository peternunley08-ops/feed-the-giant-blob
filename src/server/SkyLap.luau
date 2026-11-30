--!strict
-- Sky Lap: a ring of gates around the plaza. Fly through them in order for a lap time.
-- No coins. The server is the only clock. shortcut: best time is this session only;
-- save it on the profile when a save field is worth adding.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local SkyLap = {}

local RADIUS = 78
local GATE_COUNT = 8
local HEIGHTS = { 16, 26, 38, 48, 40, 30, 22, 14 }
local LAP_LIMIT = 40
local TAG = "SkyGate"

local CENTER = Vector3.new(0, 0, 0)

type Run = { nextGate: number, started: number }
local runs: { [Player]: Run } = {}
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
	return gate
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
			runs[player] = { nextGate = 2, started = now }
		end
		return
	end
	if now - run.started > LAP_LIMIT then
		runs[player] = nil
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
end

function SkyLap.Init()
	local map = workspace:FindFirstChild("Map")
	buildCourse(map or workspace)

	local lastHit: { [Player]: { [number]: number } } = {}
	for _, gate in CollectionService:GetTagged(TAG) do
		if gate:IsA("BasePart") then
			local index = gate:GetAttribute("Index")
			if typeof(index) == "number" then
				gate.Touched:Connect(function(hit)
					local character = hit:FindFirstAncestorOfClass("Model")
					local player = character and Players:GetPlayerFromCharacter(character)
					if not player then
						return
					end
					local stamps = lastHit[player]
					if not stamps then
						stamps = {}
						lastHit[player] = stamps
					end
					local now = os.clock()
					if stamps[index] and now - stamps[index] < 1 then
						return
					end
					stamps[index] = now
					onGate(player, index)
				end)
			end
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		lastHit[player] = nil
	end)
end

return SkyLap
