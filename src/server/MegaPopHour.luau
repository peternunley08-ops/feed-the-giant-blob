--!strict
-- Mega POP Hour: a daily Pacific-time window. The server replicates when it is active
-- and when the next one starts; clients draw banners and boost the Mega POP effect.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SafeTick = require(script.Parent.SafeTick)
local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopHourSchedule = require(ReplicatedStorage.Shared.MegaPopHourSchedule)

local settings = Config.MegaPopHour
local start = { Hour = settings.StartHour, Minute = settings.StartMinute }

local MegaPopHour = {}
local wasActive = false
local hourId = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

local function sync()
	local offset = if RunService:IsStudio() then settings.TimeOffsetSeconds else 0
	local t = now()
	local opens, closes = MegaPopHourSchedule.Window(t, start, settings.WindowMinutes, offset)
	local active = MegaPopHourSchedule.IsActive(t, start, settings.WindowMinutes, offset)
	-- Clients use unshifted GetServerTimeNow; undo the Studio-only offset on the wire.
	ReplicatedStorage:SetAttribute("MegaPopHourEndsAt", if active then closes - offset else 0)
	ReplicatedStorage:SetAttribute("MegaPopHourNextAt", opens - offset)
	if active and not wasActive then
		hourId += 1
		ReplicatedStorage:SetAttribute("MegaPopHourId", hourId)
	end
	wasActive = active
end

function MegaPopHour.Init()
	sync()
	task.spawn(function()
		while true do
			task.wait(1)
			SafeTick.Run("MegaPopHour", sync)
		end
	end)
end

return table.freeze(MegaPopHour)
