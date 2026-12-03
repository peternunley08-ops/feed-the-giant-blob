--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local NumberFormatter = require(ReplicatedStorage.Shared.NumberFormatter)
local PopImpact = require(script.Parent.PopImpact)
local Settings = Config.Dopamine
local CoinCounter = {}
local holdUntil = 0

-- The cash is already replicated. Hold the visual balance until the POP coins lift off.
function CoinCounter.Hold(seconds: number)
	holdUntil = math.max(holdUntil, os.clock() + seconds)
end

function CoinCounter.Step(
	from: number,
	target: number,
	age: number,
	duration: number,
	fromScale: number,
	reduced: boolean?
): (number, number, boolean)
	if age < 0 then
		return from, fromScale, false
	end
	local progress = if duration > 0 then math.min(age / duration, 1) else 1
	if progress >= 1 then
		return target, 1, true
	end
	local shown = from + (target - from) * progress
	local wave = if reduced then 0 else math.sin(progress * math.pi) * Settings.CashPulse
	local carry = (fromScale - 1) * (1 - progress)
	return shown, 1 + math.max(wave, carry), false
end

function CoinCounter.Bind(label: TextLabel, cash: IntValue)
	local shown = cash.Value
	local function draw()
		-- Full commas up to 999,999 (fits the pill); 2.4M-style above, so huge balances never overflow.
		label.Text = "Coins  " .. NumberFormatter.Compact(math.round(shown), 1e6)
	end
	draw()

	local scale = Instance.new("UIScale")
	scale.Parent = label
	local target = shown
	local from = shown
	local fromScale = 1
	local rollAt = 0
	local rolling = false
	local render: RBXScriptConnection? = nil

	local function stop()
		rolling = false
		if render then
			render:Disconnect()
			render = nil
		end
	end

	local function onStep(dt: number)
		local age = os.clock() - math.max(rollAt, holdUntil)
		if age < 0 then
			rolling = false
			if scale.Scale > 1 then
				scale.Scale = math.max(1, scale.Scale - dt * 2)
				fromScale = scale.Scale
			end
			return
		end
		rolling = true
		local nextShown, nextScale, done = CoinCounter.Step(
			from,
			target,
			age,
			Settings.CashRollSeconds,
			fromScale,
			PopImpact.ReducedMotion()
		)
		shown = nextShown
		scale.Scale = nextScale
		draw()
		if done then
			fromScale = 1
			stop()
		end
	end

	local changed = cash.Changed:Connect(function(value)
		from = shown
		target = value
		if not Settings.Enabled or value <= shown then
			shown = value
			scale.Scale = 1
			fromScale = 1
			draw()
			stop()
			return
		end
		fromScale = scale.Scale
		-- Cash and the POP marker can reach the client on different frames; skip grace mid-roll.
		rollAt = os.clock() + (if rolling then 0 else Settings.CashReplicationGrace)
		if not render then
			render = RunService.RenderStepped:Connect(onStep)
		end
	end)
	label.Destroying:Once(function()
		changed:Disconnect()
		stop()
	end)
end

return table.freeze(CoinCounter)
