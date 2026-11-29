--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local Settings = Config.Dopamine
local CoinCounter = {}
local holdUntil = 0

-- The cash is already replicated. Hold the visual balance until the POP coins lift off.
function CoinCounter.Hold(seconds: number)
	holdUntil = math.max(holdUntil, os.clock() + seconds)
end

function CoinCounter.Bind(label: TextLabel, cash: IntValue)
	local shown = cash.Value
	local function draw()
		label.Text = "Coins  " .. MegaPopMath.Commas(math.round(shown))
	end
	draw()

	local scale = Instance.new("UIScale")
	scale.Parent = label
	local target = shown
	local from = shown
	local rollAt = 0
	local changed = cash.Changed:Connect(function(value)
		from = shown
		target = value
		if not Settings.Enabled or value <= shown then
			shown = value
			scale.Scale = 1
			draw()
		end
		-- Cash and the POP marker can reach the client on different frames.
		rollAt = os.clock() + Settings.CashReplicationGrace
	end)
	local render = RunService.RenderStepped:Connect(function()
		if shown == target then
			return
		end
		local age = os.clock() - math.max(rollAt, holdUntil)
		if age < 0 then
			return
		end
		local progress = math.min(age / Settings.CashRollSeconds, 1)
		shown = from + (target - from) * progress
		scale.Scale = 1 + math.sin(progress * math.pi) * Settings.CashPulse
		draw()
	end)
	label.Destroying:Once(function()
		changed:Disconnect()
		render:Disconnect()
	end)
end

return table.freeze(CoinCounter)
