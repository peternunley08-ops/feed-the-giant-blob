--!strict
-- Text caps grow with the PC HUD (#384). Most of the HUD is sized with UiStyle.Scaled, not a
-- UIScale, so its 12-18 px text caps stayed small inside 2x chips. Every cap in a ScreenGui keeps
-- its authored size in attributes and is multiplied by the current HudScale. TextScaled
-- labels still shrink to fit their box, so a higher cap can never overflow. Text under a
-- HudGrow/PanelScale UIScale already grows with it, so those caps are left alone.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local BASE_MAX = "HudBaseMaxText"
local BASE_MIN = "HudBaseMinText"
local MAX_TEXT = 100 -- Roblox's TextSize ceiling

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local HUD_GROW_NAMES = { HudGrow = true, PanelScale = true }
-- Last value apply() wrote per constraint, so its own (deferred) change signal is ignored.
local tracked: { [UITextSizeConstraint]: { max: number, min: number } } = {}
local scale = 1

local function shouldScale(c: Instance): boolean
	local gui = c:FindFirstAncestorWhichIsA("LayerCollector")
	if not (gui and gui:IsA("ScreenGui")) then
		return false
	end
	local node = c.Parent
	while node and node ~= gui do
		for _, child in node:GetChildren() do
			if child:IsA("UIScale") and HUD_GROW_NAMES[child.Name] then
				return false
			end
		end
		node = node.Parent
	end
	return true
end

-- Write order keeps Min <= Max at every step (growing: Max first; shrinking: Min first).
local function setCaps(c: UITextSizeConstraint, max: number, min: number)
	if max >= c.MaxTextSize then
		c.MaxTextSize = max
		c.MinTextSize = min
	else
		c.MinTextSize = min
		c.MaxTextSize = max
	end
end

local function apply(c: UITextSizeConstraint)
	local baseMax = c:GetAttribute(BASE_MAX)
	local baseMin = c:GetAttribute(BASE_MIN)
	if type(baseMax) ~= "number" or type(baseMin) ~= "number" then
		return
	end
	local max = math.min(MAX_TEXT, UiStyle.Scaled(baseMax, scale))
	local min = math.min(max, UiStyle.Scaled(baseMin, scale))
	-- Immediate change signals can fire between the two writes. Ignore both until done.
	tracked[c] = nil
	setCaps(c, max, min)
	tracked[c] = { max = max, min = min }
end

local function track(inst: Instance)
	if not inst:IsA("UITextSizeConstraint") or tracked[inst] or not shouldScale(inst) then
		return
	end
	local c = inst :: UITextSizeConstraint
	tracked[c] = { max = c.MaxTextSize, min = c.MinTextSize }
	c:SetAttribute(BASE_MAX, c.MaxTextSize)
	c:SetAttribute(BASE_MIN, c.MinTextSize)
	-- Code that sets a new cap later (e.g. a chip that resizes) becomes the new base.
	local function rebase()
		local last = tracked[c]
		if not last or (c.MaxTextSize == last.max and c.MinTextSize == last.min) then
			return
		end
		-- Only rebase the edited cap. The other value is already scaled.
		if c.MaxTextSize ~= last.max then
			c:SetAttribute(BASE_MAX, c.MaxTextSize)
		end
		if c.MinTextSize ~= last.min then
			c:SetAttribute(BASE_MIN, c.MinTextSize)
		end
		apply(c)
	end
	c:GetPropertyChangedSignal("MaxTextSize"):Connect(rebase)
	c:GetPropertyChangedSignal("MinTextSize"):Connect(rebase)
	c.Destroying:Connect(function()
		tracked[c] = nil
	end)
	apply(c)
end

local function rescaleAll()
	local now = UiStyle.CurrentScale()
	if now == scale then
		return
	end
	scale = now
	for c in tracked do
		apply(c)
	end
end

scale = UiStyle.CurrentScale()
-- A grow scale added after its text (RegisterPanel's PanelScale) takes those caps back.
local function release(grow: Instance)
	local root = grow.Parent
	if not (grow:IsA("UIScale") and HUD_GROW_NAMES[grow.Name] and root) then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("UITextSizeConstraint") and tracked[d] then
			local baseMax, baseMin = d:GetAttribute(BASE_MAX), d:GetAttribute(BASE_MIN)
			tracked[d] = nil -- before the writes, so rebase ignores them
			if type(baseMax) == "number" and type(baseMin) == "number" then
				setCaps(d, baseMax, baseMin)
			end
		end
	end
end

-- DescendantAdded fires for every instance in a subtree parented into PlayerGui.
playerGui.DescendantAdded:Connect(function(inst)
	track(inst)
	release(inst)
end)
for _, d in playerGui:GetDescendants() do
	track(d)
end

local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescaleAll)
	end
	rescaleAll()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rescaleAll)
