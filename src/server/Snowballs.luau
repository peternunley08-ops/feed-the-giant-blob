--!strict
-- Snowball piles (issue #222). The server builds a few snow piles; "Make snowball" gives the
-- player a Snowball Tool (or one more in its Count). Using the Tool sends only an aim point.
-- The server checks it (finite, in range, rate and cooldown, caps), then flies the snowball
-- itself and bursts it into a white puff. A snowball never damages, pushes, stuns or touches
-- coins, saves or the blob economy. Christmas only, like the other village services.
-- shortcut: the ground is taken to be y = 0 (as the village stalls do); add a ground ray if
-- a pile ever goes on a hill.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnowballMath = require(ReplicatedStorage.Shared.SnowballMath)
local RemoteGuard = require(script.Parent.RemoteGuard)

local Snowballs = {}

local settings = Config.Season.Snowballs
local SNOW = Color3.fromRGB(246, 250, 255)
local PUFF_TEXTURE = "rbxasset://textures/particles/smoke_main.dds" -- built into the engine

type Flying = {
	part: Part,
	owner: Player,
	last: Vector3,
	diesAt: number,
	params: RaycastParams,
}

local flying: { Flying } = {}
local flyingByPlayer: { [Player]: number } = {}
local lastMake: { [Player]: number } = {}
local lastThrow: { [Player]: number } = {}
local ballsFolder = Instance.new("Folder")
ballsFolder.Name = "Snowballs"

local function characterRoot(player: Player): BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return root
end

local function heldCount(tool: Tool): number
	local count = tool:GetAttribute(settings.CountAttribute)
	return if typeof(count) == "number" then count else 0
end

local function setCount(tool: Tool, count: number)
	tool:SetAttribute(settings.CountAttribute, count)
	tool.ToolTip = string.format("Snowballs: %d", count)
end

-- The player's one Snowball Tool, held or in the backpack.
local function findTool(player: Player): Tool?
	local backpack = player:FindFirstChildOfClass("Backpack")
	local found = (player.Character and player.Character:FindFirstChild(settings.ToolName))
		or (backpack and backpack:FindFirstChild(settings.ToolName))
	return if found and found:IsA("Tool") then found else nil
end

local function newTool(count: number): Tool
	local tool = Instance.new("Tool")
	tool.Name = settings.ToolName
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Shape = Enum.PartType.Ball
	handle.Size = Vector3.one * settings.BallSize
	handle.Material = Enum.Material.Snow
	handle.Color = SNOW
	handle.CanCollide = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool
	setCount(tool, count)
	return tool
end

local function makeSnowball(player: Player, pile: Vector3)
	local root = characterRoot(player)
	if not root or (root.Position - pile).Magnitude > settings.ReachDistance then
		return
	end
	local now = os.clock()
	if not SnowballMath.canAct(lastMake[player], now, settings.MakeCooldownSeconds) then
		return
	end
	lastMake[player] = now

	local tool = findTool(player)
	if tool then
		setCount(tool, SnowballMath.addCount(heldCount(tool), settings.PerMake, settings.MaxHeld))
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		newTool(SnowballMath.addCount(0, settings.PerMake, settings.MaxHeld)).Parent = backpack
	end
end

-- A pile is 3-5 overlapping snow balls (the first is the middle lump) with a few sparkles.
local function buildPile(folder: Folder, center: Vector3, index: number)
	local rng = Random.new(settings.Seed + index)
	local pile = Instance.new("Model")
	pile.Name = "SnowPile"
	local middle: Part? = nil
	for i = 1, rng:NextInteger(settings.BallsMin, settings.BallsMax) do
		local size = rng:NextNumber(settings.BallSizeMin, settings.BallSizeMax)
		local angle = rng:NextNumber(0, 2 * math.pi)
		local away = if i == 1 then 0 else rng:NextNumber(0, settings.MoundSpread)
		local lump = Instance.new("Part")
		lump.Shape = Enum.PartType.Ball
		lump.Size = Vector3.one * size
		lump.Position = center
			+ Vector3.new(
				math.cos(angle) * away,
				size * (0.5 - settings.SinkShare),
				math.sin(angle) * away
			)
		lump.Material = Enum.Material.Snow
		lump.Color = SNOW
		lump.Anchored = true
		lump.CanCollide = false
		lump.CanTouch = false
		lump.CanQuery = false
		lump.Parent = pile
		middle = middle or lump
	end
	assert(middle, "a pile needs at least one lump")

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Rate = settings.SparkleRate
	sparkles.Lifetime = NumberRange.new(settings.SparkleSeconds)
	sparkles.Speed = NumberRange.new(0)
	sparkles.Size = NumberSequence.new(0.4)
	sparkles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparkles.LightEmission = 1
	sparkles.Shape = Enum.ParticleEmitterShape.Sphere
	sparkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparkles.Parent = middle

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Make snowball"
	prompt.ObjectText = "Snow pile"
	prompt.MaxActivationDistance = settings.PromptDistance
	prompt.HoldDuration = settings.PromptHoldSeconds
	prompt.RequiresLineOfSight = false
	prompt.Parent = middle
	prompt.Triggered:Connect(function(player: Player)
		makeSnowball(player, center)
	end)
	pile.PrimaryPart = middle
	pile.Parent = folder
end

local function burst(parent: Instance)
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = PUFF_TEXTURE
	puff.Rate = 0
	puff.Lifetime = NumberRange.new(settings.PuffSeconds)
	puff.Speed = NumberRange.new(settings.PuffSpeed)
	puff.SpreadAngle = Vector2.new(180, 180)
	puff.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, settings.PuffSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	puff.LightEmission = 0.3
	puff.Parent = parent
	puff:Emit(settings.PuffCount)
	Debris:AddItem(puff, settings.PuffCleanupSeconds)
end

-- A landed snowball becomes a puff where it stopped; one that hit a character puffs on them.
local function impact(ball: Part, hit: Instance?, at: Vector3)
	local character = hit and hit:FindFirstAncestorOfClass("Model")
	local root = character
		and character:FindFirstChildOfClass("Humanoid")
		and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		burst(root)
		ball:Destroy()
		return
	end
	ball.Anchored = true
	ball.CFrame = CFrame.new(at)
	ball.Transparency = 1
	burst(ball)
	Debris:AddItem(ball, settings.PuffCleanupSeconds)
end

local function countDown(player: Player)
	local left = (flyingByPlayer[player] or 1) - 1
	flyingByPlayer[player] = if left > 0 then left else nil
end

local function launch(player: Player, character: Model, start: Vector3, aim: Vector3)
	local velocity = SnowballMath.launchVelocity(
		start,
		aim,
		settings.Speed,
		workspace.Gravity,
		settings.MinFlightSeconds,
		settings.MaxFlightSeconds
	)
	local ball = Instance.new("Part")
	ball.Name = "Snowball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * settings.BallSize
	ball.Material = Enum.Material.Snow
	ball.Color = SNOW
	ball.CanCollide = false -- it can never push anyone; step() finds what it hits
	ball.CanTouch = false
	ball.CanQuery = false
	ball.CFrame = CFrame.new(start)
	ball.AssemblyLinearVelocity = velocity
	ball.Parent = ballsFolder
	ball:SetNetworkOwner(nil)
	Debris:AddItem(ball, settings.LifetimeSeconds + settings.PuffCleanupSeconds)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ballsFolder, character }
	table.insert(flying, {
		part = ball,
		owner = player,
		last = start,
		diesAt = os.clock() + settings.LifetimeSeconds,
		params = params,
	})
	flyingByPlayer[player] = (flyingByPlayer[player] or 0) + 1
end

-- Walks each snowball's path since the last frame and bursts it on the first thing it meets.
local function step()
	local now = os.clock()
	for i = #flying, 1, -1 do
		local item = flying[i]
		local part = item.part
		local position = part.Position
		local direction = position - item.last
		local result = if direction.Magnitude > 0
			then workspace:Raycast(item.last, direction, item.params)
			else nil
		if part.Parent and not result and now < item.diesAt then
			item.last = position
			continue
		end
		table.remove(flying, i)
		countDown(item.owner)
		if part.Parent then
			if result then
				impact(part, result.Instance, result.Position)
			else
				impact(part, nil, position)
			end
		end
	end
end

local function validThrow(...: any): boolean
	return select("#", ...) == 1 and SnowballMath.isFiniteVector((...))
end

local function throw(player: Player, aim: Vector3)
	local character = player.Character
	local root = characterRoot(player)
	local tool = character and character:FindFirstChild(settings.ToolName)
	if not character or not root or not tool or not tool:IsA("Tool") then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	local count = heldCount(tool)
	if not handle or not handle:IsA("BasePart") or count < 1 then
		return
	end
	local start = handle.Position
	if
		(start - root.Position).Magnitude > settings.HandReach
		or not SnowballMath.validAim(aim, root.Position, settings.MaxAimDistance)
	then
		return
	end
	local now = os.clock()
	if
		not SnowballMath.canAct(lastThrow[player], now, settings.ThrowCooldownSeconds)
		or not SnowballMath.canLaunch(
			flyingByPlayer[player] or 0,
			#flying,
			settings.PerPlayerCap,
			settings.TotalCap
		)
	then
		return
	end
	lastThrow[player] = now

	if count <= 1 then
		tool:Destroy()
	else
		setCount(tool, count - 1)
	end
	launch(player, character, start, aim)
end

function Snowballs.Init()
	if not Config.Season.Christmas then
		return
	end

	local piles = Instance.new("Folder")
	piles.Name = "SnowPiles"
	for index, center in settings.Piles do
		buildPile(piles, center, index)
	end
	piles.Parent = workspace
	ballsFolder.Parent = workspace

	RemoteGuard.On(RemoteNames.SnowballThrow, settings.ThrowsPerSecond, validThrow, throw)
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		lastMake[player] = nil
		lastThrow[player] = nil
	end)
end

return table.freeze(Snowballs)
