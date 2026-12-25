--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local SafeTick = require(script.Parent.SafeTick)
local PlayerData = require(script.Parent.PlayerData)

type Visit = {
	model: Model,
	plot: Model,
	anchor: BasePart,
	spawn: BasePart,
	body: BasePart,
	start: Vector3,
	target: Vector3,
	walkStarted: number,
	nibblingSince: number?,
	shooedAt: number?,
	hits: number,
	hitters: { [Player]: boolean },
}

local Nibblet = {}
local visits: { [Player]: Visit } = {}
local dueAt: { [Player]: number } = {}
local random = Random.new()
local studioInterval: number? = nil
local initialized = false

local function schedule(owner: Player, now: number)
	dueAt[owner] = now
		+ (studioInterval or random:NextNumber(Config.NibbletMinSeconds, Config.NibbletMaxSeconds))
end

local function findPlot(owner: Player): (Model?, BasePart?, BasePart?)
	local map = workspace:FindFirstChild("Map")
	for _, plot in CollectionService:GetTagged("Plot") do
		if map and plot:IsA("Model") and plot:IsDescendantOf(map) then
			local blob = plot:FindFirstChild("Blob")
			local anchor = plot:FindFirstChild("BlobAnchor")
			local spawn = plot:FindFirstChild("PlotSpawn")
			if
				blob
				and blob:IsA("Model")
				and blob:GetAttribute("OwnerUserId") == owner.UserId
				and anchor
				and anchor:IsA("BasePart")
				and spawn
				and spawn:IsA("BasePart")
			then
				return plot, anchor, spawn
			end
		end
	end
	return nil, nil, nil
end

local function puff(
	model: Model,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = size
	part.Position = position
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.Parent = model
	return part
end

local function visitPath(plot: Model, anchor: BasePart, spawn: BasePart): (Vector3, Vector3)
	local towardSpawn = (spawn.Position - anchor.Position) * Vector3.new(1, 0, 1)
	local spawnDistance = towardSpawn.Magnitude
	local outward = if spawnDistance > 0 then towardSpawn.Unit else Vector3.xAxis
	local side = outward:Cross(Vector3.yAxis)
	local blob = plot:FindFirstChild("Blob")
	local blobBody = blob and blob:FindFirstChild("Body")
	local blobRadius = if blobBody and blobBody:IsA("BasePart")
		then math.max(blobBody.Size.X, blobBody.Size.Z) * 0.5
		else Config.BlobBaseSize * 0.5
	local targetOutward =
		math.max(blobRadius + Config.NibbletFrontClearance, Config.NibbletMinTargetOutward)
	local startOutward = targetOutward + Config.NibbletStartExtraOutward
	local center = anchor.Position + Vector3.yAxis * 1.25
	local start = center + outward * startOutward + side * Config.NibbletStartSide
	local target = center + outward * targetOutward + side * Config.NibbletTargetSide

	return start, target
end

local function spawnVisit(
	owner: Player,
	plot: Model,
	anchor: BasePart,
	spawn: BasePart,
	now: number
)
	local start, target = visitPath(plot, anchor, spawn)

	local model = Instance.new("Model")
	model.Name = "Nibblet"
	local lavender = Color3.fromRGB(194, 163, 243)
	local peach = Color3.fromRGB(255, 182, 156)
	local ink = Color3.fromRGB(57, 36, 73)
	local body = puff(model, "Body", Vector3.new(4.6, 3.4, 4), Vector3.zero, lavender)
	model.PrimaryPart = body
	-- Only Body is anchored and moved each frame; the welds carry the rest, so a step sends
	-- players one part's position instead of ten.
	local function attach(name: string, size: Vector3, position: Vector3, color: Color3)
		local part = puff(model, name, size, position, color)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = body, part, CFrame.new(position)
		weld.Parent = part
		part.Anchored = false
	end
	for _, sign in { -1, 1 } do
		attach("Ear", Vector3.new(1, 1.45, 0.9), Vector3.new(sign * 1.3, 1.55, -0.25), peach)
		attach("Foot", Vector3.new(1.25, 0.6, 1.5), Vector3.new(sign * 1.2, -1.2, -1), peach)
		attach("Eye", Vector3.new(0.36, 0.48, 0.3), Vector3.new(sign * 0.85, 0.35, -1.78), ink)
		attach(
			"Fluff",
			Vector3.new(1.45, 1.35, 1.75),
			Vector3.new(sign * 1.73, 0.15, 0.65),
			lavender
		)
	end
	attach("Nose", Vector3.new(1.15, 0.72, 0.85), Vector3.new(0, -0.13, -1.94), peach)

	model:PivotTo(CFrame.lookAt(start, target))
	model:SetAttribute("OwnerUserId", owner.UserId)
	model:SetAttribute("State", "Walking")
	model:SetAttribute("Hits", 0)
	model:SetAttribute("MaxHits", Config.NibbletHitsToShoo)
	model:SetAttribute("Progress", 0)
	model:SetAttribute("Shooed", false)
	visits[owner] = {
		model = model,
		plot = plot,
		anchor = anchor,
		spawn = spawn,
		body = body,
		start = start,
		target = target,
		walkStarted = now,
		hits = 0,
		hitters = {},
	}
	CollectionService:AddTag(model, "Nibblet")
	model.Parent = plot
end

function Nibblet.GrowthMultiplier(owner: Player): number
	local visit = visits[owner]
	return if visit
			and visit.nibblingSince
			and not visit.shooedAt
		then Config.NibbletSlowMultiplier
		else 1
end

function Nibblet.FindHitTarget(
	origin: Vector3,
	direction: Vector3,
	maxRange: number,
	blobDistance: number?
): Model?
	local closest: Model? = nil
	local closestDepth = math.huge
	local ray = direction.Unit
	for _, visit in visits do
		local offset = visit.body.Position - origin
		local distance = offset.Magnitude
		local depth = offset:Dot(ray)
		local closerThanBlob = blobDistance == nil or depth < blobDistance
		if
			not visit.shooedAt
			and distance > 0
			and distance <= maxRange
			and depth > 0
			and depth < closestDepth
			and closerThanBlob
			and (offset - ray * depth).Magnitude <= Config.NibbletHitRadius
		then
			closest = visit.model
			closestDepth = depth
		end
	end
	return closest
end

function Nibblet.OnHit(thrower: Player, model: Model): boolean
	local ownerId = model:GetAttribute("OwnerUserId")
	local owner = if typeof(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
	local visit = owner and visits[owner]
	if not visit or visit.model ~= model or visit.shooedAt then
		return false
	end

	visit.hits += 1
	visit.hitters[thrower] = true
	model:SetAttribute("Hits", visit.hits)
	if visit.hits >= Config.NibbletHitsToShoo then
		visit.shooedAt = os.clock()
		model:SetAttribute("Shooed", true)
		model:SetAttribute("State", "Shooed")
		for hitter in visit.hitters do
			local data = if hitter.Parent == Players then PlayerData.Get(hitter) else nil
			if data then
				local foodLevel = math.clamp(data.FoodLevel, 1, #Config.Foods)
				local armLevel = math.clamp(data.ArmLevel, 1, #Config.ArmCooldowns)
				local food = Config.Foods[foodLevel]
				local cooldown = Config.ArmCooldowns[armLevel]
				if food and cooldown and cooldown > 0 then
					local coinsPerThrow =
						math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier))
					local reward = math.max(
						1,
						math.floor(coinsPerThrow / cooldown * Config.NibbletCrumbBagSeconds)
					)
					if PlayerData.AddCash(hitter, reward) then
						hitter:SetAttribute("NibbletCrumbCoins", reward)
						local shooId = hitter:GetAttribute("NibbletShooId")
						hitter:SetAttribute(
							"NibbletShooId",
							(if typeof(shooId) == "number" then shooId else 0) + 1
						)
					end
				end
			end
		end
	end
	return true
end

-- How far along the walk a visit is at a moment, 0 to 1.
local function walked(visit: Visit, at: number): number
	return math.clamp((at - visit.walkStarted) / Config.NibbletWalkSeconds, 0, 1)
end

local function finishVisit(owner: Player, visit: Visit, now: number)
	visits[owner] = nil
	visit.model:Destroy()
	if owner.Parent == Players then
		schedule(owner, now)
	end
end

function Nibblet.StudioSpawnNow(player: Player): boolean
	if not RunService:IsStudio() or visits[player] then
		return false
	end
	local plot, anchor, spawn = findPlot(player)
	if not plot or not anchor or not spawn then
		return false
	end
	spawnVisit(player, plot, anchor, spawn, os.clock())
	return true
end

function Nibblet.StudioSetInterval(seconds: number)
	if not RunService:IsStudio() or not (seconds > 0 and seconds < math.huge) then
		return
	end
	studioInterval = seconds
	local now = os.clock()
	for owner in dueAt do
		schedule(owner, now)
	end
end

function Nibblet.Init()
	if initialized then
		return
	end
	initialized = true
	Players.PlayerRemoving:Connect(function(owner)
		local visit = visits[owner]
		if visit then
			finishVisit(owner, visit, os.clock())
		end
		dueAt[owner] = nil
		for _, other in visits do
			other.hitters[owner] = nil
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for owner, visit in visits do
			if not visit.shooedAt then
				visit.start, visit.target = visitPath(visit.plot, visit.anchor, visit.spawn)
			end
			if visit.shooedAt then
				local progress =
					math.clamp((now - visit.shooedAt) / Config.NibbletEscapeSeconds, 0, 1)
				local escape = (visit.start - visit.target).Unit
				-- Start the roll at the current point on the path.
				local position = visit.start:Lerp(visit.target, walked(visit, visit.shooedAt))
					+ escape * (progress * Config.NibbletEscapeStuds)
				visit.body.CFrame = CFrame.lookAlong(position, escape)
					* CFrame.Angles(-progress * 2 * math.pi, 0, 0)
				if progress >= 1 then
					finishVisit(owner, visit, now)
				end
			elseif visit.nibblingSince then
				visit.body.CFrame = CFrame.lookAlong(visit.target, visit.target - visit.start)
				if now - visit.nibblingSince >= Config.NibbletMaxStaySeconds then
					finishVisit(owner, visit, now)
				end
			else
				local progress = walked(visit, now)
				local position = visit.start:Lerp(visit.target, progress)
				local waddle = math.sin(progress * 48 * math.pi) * 0.1
				visit.body.CFrame = CFrame.lookAlong(position, visit.target - visit.start)
					* CFrame.Angles(0, 0, waddle)
				-- Only the status bar reads this; whole percents keep it to 5 updates a second.
				visit.model:SetAttribute("Progress", math.floor(progress * 100) / 100)
				if progress >= 1 then
					visit.nibblingSince = now
					visit.model:SetAttribute("State", "Nibbling")
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			SafeTick.Run("Nibblet", function()
				local now = os.clock()
				for _, owner in Players:GetPlayers() do
					local due = dueAt[owner]
					if not visits[owner] and (not due or now >= due) then
						local plot, anchor, spawn = findPlot(owner)
						if plot and anchor and spawn then
							schedule(owner, now)
							local character = owner.Character
							local root = character and character:FindFirstChild("HumanoidRootPart")
							local humanoid = character
								and character:FindFirstChildOfClass("Humanoid")
							if
								due
								and root
								and root:IsA("BasePart")
								and humanoid
								and humanoid.Health > 0
								and (root.Position - anchor.Position).Magnitude
									<= Config.FeedRange
							then
								spawnVisit(owner, plot, anchor, spawn, now)
							end
						else
							dueAt[owner] = nil
						end
					end
				end
			end)
			task.wait(Config.NibbletPollSeconds)
		end
	end)
end

return table.freeze(Nibblet)
