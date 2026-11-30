--!strict
-- Blobmas village tree: server-wide throw meter and lit-tree world boost (issue #134).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local VillageTreeMath = require(ReplicatedStorage.Shared.VillageTreeMath)

local VillageTree = {}

local treeSettings = Config.Season.Village.Tree
local progressAttr = treeSettings.ProgressAttribute
local targetAttr = treeSettings.TargetAttribute
local litAttr = treeSettings.LitAttribute

local progress = 0
local litCount = 0
local boostEndsAt = 0
local cooldownUntil = 0
local cycleTarget: number? = nil
local publishedProgress = -1
local publishedTarget = -1
local publishedLit = -1
local lastPublish = -math.huge
local pendingPublish = false

local function now(): number
	return workspace:GetServerTimeNow()
end

local function currentTarget(): number
	return VillageTreeMath.throwTarget(#Players:GetPlayers())
end

local function effectiveTarget(): number
	local live = currentTarget()
	if progress <= 0 then
		cycleTarget = nil
		return live
	end
	-- Ratchet: a cycle's goal can rise when players join but never drops mid-cycle,
	-- so a leaver can't leave the bar stuck "full" without lighting.
	local held = math.max(cycleTarget or live, live)
	cycleTarget = held
	return held
end

function VillageTree.MassMultiplier(): number
	if now() < boostEndsAt then
		return treeSettings.BoostMultiplier
	end
	return 1
end

local function markDirty()
	pendingPublish = true
end

local function publish()
	local t = now()
	local target = effectiveTarget()
	local dirty = publishedProgress ~= progress
		or publishedTarget ~= target
		or publishedLit ~= litCount
	if not dirty then
		pendingPublish = false
		return
	end
	if t - lastPublish < treeSettings.AttributePublishSeconds then
		pendingPublish = true
		return
	end
	publishedProgress = progress
	publishedTarget = target
	publishedLit = litCount
	lastPublish = t
	workspace:SetAttribute(progressAttr, progress)
	workspace:SetAttribute(targetAttr, target)
	workspace:SetAttribute(litAttr, litCount)
	pendingPublish = false
end

local function lightTree()
	progress = 0
	cycleTarget = nil
	litCount += 1
	local endsAt = now() + treeSettings.BoostSeconds
	boostEndsAt = endsAt
	cooldownUntil = now() + treeSettings.CooldownSeconds
	publish() -- throttled; the publish loop flushes it within AttributePublishSeconds
end

local function registerThrow()
	if not Config.Season.Christmas then
		return
	end
	local t = now()
	if t < cooldownUntil then
		return
	end
	progress += 1
	if progress == 1 then
		cycleTarget = currentTarget()
	end
	markDirty()
	if progress >= effectiveTarget() then
		lightTree()
	end
end

function VillageTree.OnThrow(_player: Player)
	registerThrow()
end

function VillageTree.StudioAddThrows(count: number): boolean
	if not RunService:IsStudio() or typeof(count) ~= "number" or count < 1 then
		return false
	end
	local steps = math.min(math.floor(count), treeSettings.TargetMax)
	for _ = 1, steps do
		registerThrow()
	end
	return true
end

function VillageTree.Init()
	if not Config.Season.Christmas then
		return
	end

	publishedProgress = 0
	publishedTarget = currentTarget()
	publishedLit = 0
	lastPublish = now()
	workspace:SetAttribute(progressAttr, 0)
	workspace:SetAttribute(targetAttr, publishedTarget)
	workspace:SetAttribute(litAttr, 0)

	Players.PlayerAdded:Connect(function()
		markDirty()
	end)
	Players.PlayerRemoving:Connect(function()
		markDirty()
	end)

	task.spawn(function()
		while true do
			task.wait(treeSettings.AttributePublishSeconds)
			if pendingPublish then
				publish()
			end
		end
	end)
end

return table.freeze(VillageTree)
