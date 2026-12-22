--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local PopImpact = require(script.Parent.PopImpact)
local Settings = Config.Dopamine
local FloatLabel = {}
type Label = { board: BillboardGui, text: TextLabel, anchor: Attachment }
local free: { Label } = {}
local made = 0
local random = Random.new()

local function acquire(): Label?
	local pooled = table.remove(free)
	if pooled then
		return pooled
	end
	if made >= Settings.LabelPool then
		return nil
	end
	made += 1
	local anchor = Instance.new("Attachment")
	local board = Instance.new("BillboardGui")
	board.Adornee = anchor
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.Size = UDim2.fromOffset(Settings.LabelSize.X, Settings.LabelSize.Y)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Parent = board
	return { board = board, text = text, anchor = anchor }
end

function FloatLabel.Show(origin: Vector3, message: string, color: Color3)
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local item = if gui then acquire() else nil
	if not item then
		return
	end
	local camera = workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
	local reduced = PopImpact.ReducedMotion()
	local drift = if reduced
		then Vector3.zero
		else right * random:NextNumber(-Settings.LabelDrift, Settings.LabelDrift)
	local arc = if reduced then 0 else Settings.LabelArc
	local start = origin + Settings.LabelOffset
	item.anchor.Parent = workspace.Terrain
	item.anchor.WorldPosition = start
	item.text.Text = message
	item.text.TextColor3 = color
	item.text.TextTransparency = 0
	item.text.TextStrokeTransparency = 0
	item.board.Parent = gui
	task.spawn(function()
		local t = 0
		while t < 1 and item.board.Parent do
			item.anchor.WorldPosition = start
				+ drift * t
				+ Vector3.yAxis * (arc * math.sin(t * math.pi))
			item.text.TextTransparency = t
			item.text.TextStrokeTransparency = t
			t += RunService.RenderStepped:Wait() / Settings.LabelSeconds
		end
		if item.board.Parent and item.anchor.Parent then
			item.board.Parent = nil
			item.anchor.Parent = nil
			table.insert(free, item)
		else
			item.board:Destroy()
			item.anchor:Destroy()
			made = math.max(0, made - 1)
		end
	end)
end

function FloatLabel.Coins(origin: Vector3, coins: number, hits: number, perfect: boolean?)
	local color = Settings.LabelColor
	for _, tier in Settings.ComboTiers do
		if hits >= tier.Hits then
			color = tier.Color
		end
	end
	local amount = "+" .. MegaPopMath.Commas(coins)
	if perfect then
		-- Server total already includes the timing bonus.
		FloatLabel.Show(origin, "Perfect! " .. amount, Color3.fromRGB(255, 222, 70))
	else
		FloatLabel.Show(origin, amount, color)
	end
end

return table.freeze(FloatLabel)
