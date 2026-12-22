--!strict
-- Avatar arm swing on each throw and a two-arm cheer on each POP, for every player. Drawn on
-- this client only, on top of the walk and idle animations. Skipped under Reduced Motion.
-- shortcut: R15 avatars only; R6 shoulders turn on another axis, add them if the game allows R6.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArmMovesMath = require(ReplicatedStorage.Shared.ArmMovesMath)
local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local Settings = Config.ArmMoves

type Joint = Motor6D | AnimationConstraint
type Move = { keys: any, startedAt: number, seconds: number, joints: { Joint } }

local ArmMoves = {}
local moves: { [Player]: Move } = {}
local connection: RBXScriptConnection? = nil
local clickedAt = -math.huge
local ECHO_SECONDS = 1 -- longer than a slow round trip to the server

local function shoulder(character: Model, side: string): Joint?
	local arm = character:FindFirstChild(side .. "UpperArm")
	local joint = arm and arm:FindFirstChild(side .. "Shoulder")
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

-- The Animator writes Transform each frame before PreSimulation, so blend over it here.
local function step()
	local now = os.clock()
	for player, move in moves do
		local t = (now - move.startedAt) / move.seconds
		if t >= 1 or player.Parent ~= Players then
			moves[player] = nil
			continue
		end
		local angle = math.rad(ArmMovesMath.sample(move.keys, t))
		local weight = ArmMovesMath.weight(t, Settings.BlendIn, Settings.BlendOut)
		for _, joint in move.joints do
			joint.Transform = joint.Transform:Lerp(CFrame.Angles(angle, 0, 0), weight)
		end
	end
	if next(moves) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function start(player: Player, keys: any, seconds: number, sides: { string })
	local character = player.Character
	if not character or PopImpact.ReducedMotion() then
		return
	end
	local joints: { Joint } = {}
	for _, side in sides do
		local joint = shoulder(character, side)
		if joint then
			table.insert(joints, joint)
		end
	end
	if #joints == 0 then
		return
	end
	moves[player] = { keys = keys, startedAt = os.clock(), seconds = seconds, joints = joints }
	if not connection then
		connection = RunService.PreSimulation:Connect(step)
	end
end

-- A click swings right away, so the server's echo of a clicked throw is ignored. Echoes with no
-- recent click are the Auto-Thrower's.
function ArmMoves.Throw(player: Player, echo: boolean?)
	local now = os.clock()
	if echo and now - clickedAt < ECHO_SECONDS then
		return
	elseif not echo and player == Players.LocalPlayer then
		clickedAt = now
	end
	local current = moves[player]
	if current and current.keys == Settings.Cheer.Keys then
		return
	end
	local level = player:GetAttribute("ArmLevel")
	local cooldown = Config.ArmCooldowns[if typeof(level) == "number" then level else 1]
		or Config.ArmCooldowns[1]
	local seconds = math.clamp(cooldown, Settings.Throw.MinSeconds, Settings.Throw.Seconds)
	start(player, Settings.Throw.Keys, seconds, { "Right" })
end

local function watch(player: Player)
	local previous = player:GetAttribute("Pops")
	player:GetAttributeChangedSignal("Pops"):Connect(function()
		local pops = player:GetAttribute("Pops")
		-- The first value is the saved count loading in, not a POP.
		if typeof(pops) == "number" and typeof(previous) == "number" and pops > previous then
			start(player, Settings.Cheer.Keys, Settings.Cheer.Seconds, { "Left", "Right" })
		end
		previous = pops
	end)
end

function ArmMoves.Init()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		moves[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return table.freeze(ArmMoves)
