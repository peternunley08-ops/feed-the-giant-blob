--!strict
-- Goal arrow (issue #335): a big cyan 3D arrow floating just ahead of the player, pointing at
-- the current goal (BlobGuideMath.GoalId). Client-only visual. Hidden while the Blob Guide
-- beam is guiding, when the player is there, or when Settings turns it off.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobGuideMath = require(ReplicatedStorage.Shared.BlobGuideMath)
local Config = require(ReplicatedStorage.Shared.Config)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PlotSigns = require(script.Parent.PlotSigns)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

local GUIDE = Config.BlobGuide
local SHAFT = Vector3.new(1.2, 0.4, 3.2)
local HEAD_HALF_WIDTH, HEAD_LENGTH = 1.5, 2.4

local player = Players.LocalPlayer
local GoalArrow = {}

local TASK_KINDS: { [string]: string } = {}
for _, def in Config.TaskBoard.Pool do
	TASK_KINDS[def.Id] = def.Kind
end

local function piece(model: Model, class: string, size: Vector3, offset: CFrame): BasePart
	local part = Instance.new(class) :: BasePart
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow, part.Material, part.Color = false, Enum.Material.Neon, GUIDE.BeamColor
	part.Size, part.CFrame = size, offset
	part.Parent = model
	return part
end

-- Flat arrow lying level, tip toward the model's LookVector (-Z). Two mirrored wedges, each
-- turned on its side, make the triangle head.
local function buildArrow(): Model
	local model = Instance.new("Model")
	model.Name = "GoalArrow"
	model.PrimaryPart = piece(model, "Part", SHAFT, CFrame.new())
	local headZ = -SHAFT.Z / 2 - HEAD_LENGTH / 2
	local headSize = Vector3.new(SHAFT.Y, HEAD_HALF_WIDTH, HEAD_LENGTH)
	for _, side in { 1, -1 } do
		local offset = CFrame.new(side * HEAD_HALF_WIDTH / 2, 0, headZ)
			* CFrame.Angles(0, 0, -side * math.pi / 2)
		piece(model, "WedgePart", headSize, offset)
	end
	local outline = Instance.new("Highlight")
	outline.FillTransparency, outline.OutlineColor = 1, UiStyle.Ink
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model
	return model
end

-- The active Task Board task's kind, from the same attribute TaskBoardUI reads.
local function activeTaskKind(): string?
	local raw = player:GetAttribute("TaskBoardJson")
	if typeof(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(data) ~= "table" or typeof(data.tasks) ~= "table" then
		return nil
	end
	local row = if typeof(data.activeIndex) == "number" then data.tasks[data.activeIndex] else nil
	return if typeof(row) == "table" and typeof(row.id) == "string" then TASK_KINDS[row.id] else nil
end

local function pickTarget(cash: number, at: Vector3): Vector3?
	-- The tutorial draws its own beam, and goals live on the home map, so stay hidden otherwise.
	-- TutorialDone == true also waits for the attribute to replicate on join.
	if
		player:GetAttribute("GoalArrow") == false
		or player:GetAttribute("BlobGuideActive")
		or player:GetAttribute("TutorialDone") ~= true
		or WorldMath.ZoneIndexAt(at) ~= 1
	then
		return nil
	end
	local unlocked = WorldMath.SanitizeUnlocked(player:GetAttribute("UnlockedWorld"))
	local id = BlobGuideMath.GoalId(true, unlocked, cash, activeTaskKind())
	if not id then
		return nil
	end
	local _, plotSpawn = PlotSigns.FindOwnPlot(player.UserId)
	return (
		BlobGuideMath.TargetPosition(id, unlocked, if plotSpawn then plotSpawn.Position else nil)
	)
end

function GoalArrow.Init()
	local stats = Startup.Wait(player, "leaderstats", "GoalArrow")
	local cashValue = stats and Startup.Wait(stats, "Cash", "GoalArrow")
	if not cashValue or not cashValue:IsA("IntValue") then
		return
	end
	local arrow = buildArrow()
	local target: Vector3? = nil
	local nextPick = 0

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if now >= nextPick and root and root:IsA("BasePart") then
			nextPick = now + GUIDE.ArrowPickSeconds
			target = pickTarget(cashValue.Value, root.Position)
		end
		local goal = target
		-- HasArrived also covers standing right on the goal (no direction to point).
		if
			not goal
			or not root
			or not root:IsA("BasePart")
			or BlobGuideMath.HasArrived(root.Position, goal, GUIDE.ArriveStuds)
		then
			arrow.Parent = nil
			return
		end
		local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Unit
		local bounce = if PopImpact.ReducedMotion()
			then 0
			else math.sin(now * GUIDE.ArrowBounceSpeed) * GUIDE.ArrowBounceStuds
		local at = root.Position
			+ flat * GUIDE.ArrowAheadStuds
			+ Vector3.new(0, GUIDE.ArrowHeightStuds + bounce, 0)
		arrow:PivotTo(CFrame.lookAt(at, at + flat))
		if arrow.Parent ~= workspace then
			arrow.Parent = workspace
		end
	end)
end

return table.freeze(GoalArrow)
