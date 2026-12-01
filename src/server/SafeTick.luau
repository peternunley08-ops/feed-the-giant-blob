--!strict
-- Runs one tick of a long-lived server loop so a single error cannot kill the loop.
-- The loop and its task.wait stay in the caller, outside the pcall.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local SafeTick = {}

local lastWarnAt: { [string]: number } = {}

-- True at most once per loop name every Config.LoopWarnSeconds.
function SafeTick.ShouldWarn(name: string, now: number): boolean
	local last = lastWarnAt[name]
	if last and now - last < Config.LoopWarnSeconds then
		return false
	end
	lastWarnAt[name] = now
	return true
end

function SafeTick.Run(name: string, tick: () -> ())
	local ok, err = pcall(tick)
	if not ok and SafeTick.ShouldWarn(name, os.clock()) then
		warn(("[%s] loop tick failed, loop keeps running: %s"):format(name, tostring(err)))
	end
end

return table.freeze(SafeTick)
