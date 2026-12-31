--!strict
-- Layer a quick underhand toss over the avatar's normal walk/idle animation.
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local ThrowPose = {}
type Joint = AnimationConstraint | Motor6D
local active: { [Joint]: number } = {}

function ThrowPose.Weight(t: number): number
	local peak = Config.BlobLife.ThrowPeak
	local x = math.clamp(if t < peak then t / peak else (1 - t) / (1 - peak), 0, 1)
	return x * x * (3 - 2 * x)
end

local function swing(joint: Instance?, pitch: number, roll: number)
	if not joint or not (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
		return
	end
	local j: Joint = joint
	if active[j] then
		return
	end
	active[j] = 0
	local basis = if j:IsA("Motor6D") then j.C0.Rotation else CFrame.identity
	local goal = basis:Inverse() * CFrame.Angles(math.rad(pitch), 0, math.rad(roll)) * basis
	local original: CFrame? = nil
	-- Remove our offset before the Animator runs, including on frames where it skips this joint.
	local reset = RunService.PreAnimation:Connect(function()
		if original and j.Parent then
			j.Transform = original
		end
		original = nil
	end)
	local step: RBXScriptConnection
	step = RunService.PreSimulation:Connect(function(dt)
		local t = active[j] + dt / Config.BlobLife.ThrowSeconds
		if t >= 1 or not j:IsDescendantOf(workspace) or PopImpact.ReducedMotion() then
			reset:Disconnect()
			step:Disconnect()
			active[j] = nil
			return
		end
		active[j] = t
		original = j.Transform
		j.Transform = j.Transform:Lerp(goal, ThrowPose.Weight(t))
	end)
end

function ThrowPose.Play(hand: BasePart)
	local character = hand.Parent
	if not character or PopImpact.ReducedMotion() then
		return
	end
	if hand.Name == "RightHand" then
		local arm = character:FindFirstChild("RightUpperArm")
		local forearm = character:FindFirstChild("RightLowerArm")
		swing(arm and arm:FindFirstChild("RightShoulder"), 76, 12)
		swing(forearm and forearm:FindFirstChild("RightElbow"), 23, 0)
	elseif hand.Name == "Right Arm" then
		local torso = character:FindFirstChild("Torso")
		swing(torso and torso:FindFirstChild("Right Shoulder"), 90, 12)
	end
end

return table.freeze(ThrowPose)
