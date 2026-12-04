--!strict
-- Text caps grow with the PC HUD (#380). UITextSizeConstraint caps are screen pixels and
-- ignore UIScale, so a HUD grown 2x kept 12-15 px words. Every cap in a ScreenGui keeps
-- its authored size in attributes and is multiplied by the current HudScale. TextScaled
-- labels still shrink to fit their box, so a higher cap can never overflow.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local UiStyle = require(script.Parent:WaitForChild("UiStyle"))

local BASE_MAX = "HudBaseMaxText"
local BASE_MIN = "HudBaseMinText"
local MAX_TEXT = 100 -- Roblox's TextSize ceiling

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local tracked: { [UITextSizeConstraint]: true } = {}
local scale = 1
local applying = false

local function inScreenGui(c: Instance): boolean
	local gui = c:FindFirstAncestorWhichIsA("LayerCollector")
	return gui ~= nil and gui:IsA("ScreenGui")
end

local function apply(c: UITextSizeConstraint)
	local baseMax = c:GetAttribute(BASE_MAX)
	local baseMin = c:GetAttribute(BASE_MIN)
	if type(baseMax) ~= "number" or type(baseMin) ~= "number" then
		return
	end
	applying = true
	c.MaxTextSize = math.min(MAX_TEXT, UiStyle.Scaled(baseMax, scale))
	c.MinTextSize = math.min(c.MaxTextSize, UiStyle.Scaled(baseMin, scale))
	applying = false
end

local function track(inst: Instance)
	if not inst:IsA("UITextSizeConstraint") or tracked[inst] or not inScreenGui(inst) then
		return
	end
	local c = inst :: UITextSizeConstraint
	tracked[c] = true
	c:SetAttribute(BASE_MAX, c.MaxTextSize)
	c:SetAttribute(BASE_MIN, c.MinTextSize)
	-- Code that sets a new cap later (e.g. a chip that resizes) becomes the new base.
	local function rebase()
		if not applying then
			c:SetAttribute(BASE_MAX, c.MaxTextSize)
			c:SetAttribute(BASE_MIN, c.MinTextSize)
			apply(c)
		end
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
-- Constraints are often parented before their label joins PlayerGui, so catch both.
playerGui.DescendantAdded:Connect(function(inst)
	if inst:IsA("UITextSizeConstraint") then
		track(inst)
	else
		for _, d in inst:GetDescendants() do
			track(d)
		end
	end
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
