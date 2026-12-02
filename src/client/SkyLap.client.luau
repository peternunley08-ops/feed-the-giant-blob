--!strict
-- The server flies the character through the rings and owns the clock.
-- This plays the short spin when a new best time lands, and shows the candy arches only
-- while the player is near the start gate or flying a lap, so the sky stays clean from plots.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local SkyLapMath = require(ReplicatedStorage.Shared.SkyLapMath)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local SHOW_DISTANCE = Config.SkyLap.ShowDistance

local player = Players.LocalPlayer

local function rootOf(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function startGatePos(): Vector3?
	for _, gate in CollectionService:GetTagged("SkyGate") do
		if gate:IsA("BasePart") and gate:GetAttribute("Index") == 1 then
			return gate.Position
		end
	end
	return nil
end

-- Hide locally only: the server's invisible trigger boxes keep working either way.
local function showCourse(visible: boolean)
	local transparency = if visible then 0 else 1
	for _, gate in CollectionService:GetTagged("SkyGate") do
		for _, d in gate:GetDescendants() do
			if d:IsA("BasePart") then
				if d.LocalTransparencyModifier ~= transparency then
					d.LocalTransparencyModifier = transparency
				end
			elseif d:IsA("BillboardGui") and d.Enabled ~= visible then
				d.Enabled = visible
			end
		end
	end
end

local function syncVisibility()
	local root = rootOf()
	local visible = SkyLapMath.shouldShow(
		if root then root.Position else nil,
		startGatePos(),
		SHOW_DISTANCE,
		player:GetAttribute("SkyLapActive") == true
	)
	showCourse(visible)
end

syncVisibility()
CollectionService:GetInstanceAddedSignal("SkyGate"):Connect(syncVisibility)
player:GetAttributeChangedSignal("SkyLapActive"):Connect(syncVisibility)

task.spawn(function()
	while true do
		task.wait(0.2)
		syncVisibility()
		local cheer = player:GetAttribute("SkyLapCheer")
		if
			typeof(cheer) == "number"
			and workspace:GetServerTimeNow() - cheer < 0.4
			and not PopImpact.ReducedMotion()
		then
			local root = rootOf()
			if root then
				root.AssemblyAngularVelocity = Vector3.yAxis * 8
			end
		end
	end
end)
