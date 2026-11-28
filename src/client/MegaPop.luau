--!strict
-- The Mega POP: a 0.35 s wind-up, then a big burst, a screen shake and a bouncy coin number.
--
-- Client only and purely cosmetic. The server has already paid the coins and reset the blob
-- before any of this runs; the number shown is read from the leaderstats Cash change, never
-- sent anywhere. PopFx calls MegaPop.Play when a blob's Pops count goes up.
-- Numbers live in Config.MegaPop; budgets and shake math in Shared/MegaPopMath.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local MutationMath = require(ReplicatedStorage.Shared.MutationMath)
local BlobLife = require(script.Parent.BlobLife)
local Hud = require(script.Parent.HudController)
local MegaPopPieces = require(script.Parent.MegaPopPieces)
local PopCam = require(script.Parent.PopCam)
local SoundFx = require(script.Parent.SoundFx)

local Settings = Config.MegaPop
local mutationLooks = (Settings.Mutations :: any) :: { [string]: { Color: Color3, Label: string } }

-- What the blob looked like just before it popped (PopFx keeps this while it is full).
export type Snapshot = {
	center: Vector3,
	height: number,
	color: Color3,
	tier: number,
	mutation: string,
}
type Shake = { amplitude: number, startedAt: number, seed: number }
type CashEvent = { at: number, delta: number }

local MegaPop = {}

local random = Random.new()
local shakes: { Shake } = {}
local cashLog: { [Player]: { CashEvent } } = {}
local cashConnections: { [Player]: { RBXScriptConnection } } = {}
local hudGui: Instance? = nil
local started = false

-- How far from the POP (seconds) a Cash change still counts as its payout.
local CASH_WINDOW = 1
local CASH_LOG_SIZE = 8
local TEXT_POP_SECONDS = 0.35
local TEXT_FADE_SHARE = 0.35
local DARK_STROKE = Color3.fromRGB(40, 24, 70)

local function reducedMotion(): boolean
	local ok, value = pcall(function(): any
		local gameSettings: any = UserSettings():GetService("UserGameSettings")
		return gameSettings.ReducedMotion
	end)
	return ok and value == true
end

-- Coins ---------------------------------------------------------------------------------

local function watchCash(owner: Player)
	local connections: { RBXScriptConnection } = {}
	cashConnections[owner] = connections
	local function hookValue(value: Instance)
		if value.Name ~= "Cash" or not value:IsA("IntValue") then
			return
		end
		local last = value.Value
		table.insert(
			connections,
			value.Changed:Connect(function(current: number)
				local delta = current - last
				last = current
				if delta <= 0 then
					return
				end
				local log = cashLog[owner] or {}
				cashLog[owner] = log
				table.insert(log, { at = os.clock(), delta = delta })
				if #log > CASH_LOG_SIZE then
					table.remove(log, 1)
				end
			end)
		)
	end
	local function hookStats(folder: Instance)
		if folder.Name == "leaderstats" then
			table.insert(connections, folder.ChildAdded:Connect(hookValue))
			for _, child in folder:GetChildren() do
				hookValue(child)
			end
		end
	end
	table.insert(connections, owner.ChildAdded:Connect(hookStats))
	local stats = owner:FindFirstChild("leaderstats")
	if stats then
		hookStats(stats)
	end
end

local function unwatchCash(owner: Player)
	for _, connection in cashConnections[owner] or {} do
		connection:Disconnect()
	end
	cashConnections[owner] = nil
	cashLog[owner] = nil
end

-- The POP payout is one Cash change; take the biggest one near the POP. If none arrived
-- (no leaderstats yet), show the base payout for the popped tier and mutation.
local function payoutOf(owner: Player, popAt: number, snapshot: Snapshot): number
	local best = 0
	for _, event in cashLog[owner] or {} do
		if math.abs(event.at - popAt) <= CASH_WINDOW and event.delta > best then
			best = event.delta
		end
	end
	if best > 0 then
		return best
	end
	return BlobMath.PopPayout(snapshot.tier, snapshot.mutation)
end

-- Payoff text ---------------------------------------------------------------------------

local function textLabel(
	parent: Instance,
	text: string,
	color: Color3,
	top: number,
	height: number
): (TextLabel, UIStroke)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, top)
	label.Size = UDim2.fromScale(1, height)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Color = DARK_STROKE
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = parent
	return label, stroke
end

-- "SPARKLY POP! x1.5" and/or "BLUE BLOB!" under the number, or "" for a plain POP.
local function subtitleOf(owner: Player, snapshot: Snapshot): (string, Color3?)
	local parts: { string } = {}
	local mutation = mutationLooks[snapshot.mutation]
	if mutation then
		local multiplier = MutationMath.PayoutMultiplier(snapshot.mutation)
		table.insert(parts, ("%s x%g"):format(mutation.Label, multiplier))
	end
	local tier = owner:GetAttribute("Tier")
	if typeof(tier) == "number" and tier > snapshot.tier then
		local name = Config.BlobTiers[math.clamp(tier, 1, #Config.BlobTiers)]
		table.insert(parts, name:upper() .. " BLOB!")
	end
	return table.concat(parts, "  "), if mutation then mutation.Color else nil
end

local function showPayoff(owner: Player, snapshot: Snapshot, coins: number, isMine: boolean)
	local gui = hudGui
	if not gui or not gui.Parent then
		return
	end
	local size = Settings.TextSize * (if isMine then 1 else Settings.OtherTextScale)
	local anchor = Instance.new("Attachment")
	anchor.Name = "MegaPopText"
	anchor.WorldPosition = snapshot.center + Vector3.yAxis * snapshot.height * 0.55
	anchor.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Adornee = anchor
	board.AlwaysOnTop = isMine
	board.LightInfluence = 0
	board.MaxDistance = if isMine then math.huge else Settings.FarDistance
	board.Size = UDim2.fromOffset(size.X, size.Y)
	board.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = board

	local subtitle, mutationColor = subtitleOf(owner, snapshot)
	local mainHeight = if subtitle == "" then 1 else 0.62
	local main, mainStroke = textLabel(
		board,
		"+" .. MegaPopMath.Commas(coins) .. " COINS!",
		mutationColor or Settings.TextColor,
		0,
		mainHeight
	)
	local labels = { main }
	local strokes = { mainStroke }
	if subtitle ~= "" then
		local sub, subStroke =
			textLabel(board, subtitle, Settings.TierTextColor, mainHeight, 1 - mainHeight)
		table.insert(labels, sub)
		table.insert(strokes, subStroke)
	end

	local seconds = Settings.TextSeconds
	local bounce = TweenInfo.new(TEXT_POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(scale, bounce, { Scale = 1 }):Play()
	local rise = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	-- Terrain sits at the origin, so the attachment's Position is its world position.
	TweenService:Create(anchor, rise, {
		Position = anchor.Position + Vector3.yAxis * Settings.TextRise,
	}):Play()
	local fade = TweenInfo.new(
		seconds * TEXT_FADE_SHARE,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In,
		0,
		false,
		seconds * (1 - TEXT_FADE_SHARE)
	)
	for _, label in labels do
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	end
	for _, stroke in strokes do
		TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	end
	task.delay(seconds, function()
		board:Destroy()
		anchor:Destroy()
	end)
end

-- Camera shake --------------------------------------------------------------------------

local function addShake(amplitude: number)
	if amplitude <= 0 or not Settings.ShakeEnabled or reducedMotion() then
		return
	end
	table.insert(shakes, {
		amplitude = amplitude,
		startedAt = os.clock(),
		seed = random:NextNumber(0, 2 * math.pi),
	})
end

-- Runs after the camera scripts and POP Cam. Translation only: the default camera rebuilds
-- its position every frame and POP Cam sets an absolute CFrame, so the offset never builds
-- up, never turns the view and never fights POP Cam's swing.
local function applyShake()
	if #shakes == 0 then
		return
	end
	local now = os.clock()
	local total = Vector2.zero
	for index = #shakes, 1, -1 do
		local shake = shakes[index]
		local elapsed = now - shake.startedAt
		if elapsed >= Settings.ShakeSeconds then
			table.remove(shakes, index)
		else
			total += MegaPopMath.ShakeOffset(shake.amplitude, elapsed, shake.seed)
		end
	end
	local camera = workspace.CurrentCamera
	local swinging = PopCam.IsRunning()
	if not camera or (camera.CameraType ~= Enum.CameraType.Custom and not swinging) then
		return
	end
	local share = if swinging then Settings.PopCamShake else 1
	local view = camera.CFrame
	camera.CFrame = view + (view.RightVector * total.X + view.UpVector * total.Y) * share
end

-- The POP -------------------------------------------------------------------------------

local function burst(owner: Player, snapshot: Snapshot, isMine: boolean, popAt: number)
	SoundFx.Pop(snapshot.center, isMine)
	local camera = workspace.CurrentCamera
	local distance = if camera
		then (camera.CFrame.Position - snapshot.center).Magnitude
		else math.huge
	if not isMine and distance > Settings.FarDistance then
		return
	end
	MegaPopPieces.Burst({
		center = snapshot.center,
		height = snapshot.height,
		tier = snapshot.tier,
		gooColor = snapshot.color,
		budget = MegaPopMath.Budget(snapshot.height, snapshot.tier, isMine),
	})
	addShake(MegaPopMath.ShakeAmplitude(isMine, distance, snapshot.height))
	showPayoff(owner, snapshot, payoutOf(owner, popAt, snapshot), isMine)
end

-- Wind-up now, burst in Config.MegaPop.WindUpSeconds.
function MegaPop.Play(owner: Player, snapshot: Snapshot, isMine: boolean)
	local popAt = os.clock()
	local body = Hud.FindBlob(owner)
	local model = body and body.Parent
	if model and model:IsA("Model") then
		BlobLife.WindUp(model, Settings.WindUpSeconds)
	end
	if isMine then
		SoundFx.WindUp(Settings.WindUpSeconds)
	end
	task.delay(Settings.WindUpSeconds, burst, owner, snapshot, isMine, popAt)
end

-- `gui` holds the payoff text (PopFx passes the BlobHUD it already waited for).
function MegaPop.Init(gui: Instance)
	hudGui = gui
	if started then
		return
	end
	started = true
	MegaPopPieces.Init()
	RunService:BindToRenderStep("MegaPopShake", Enum.RenderPriority.Camera.Value + 3, applyShake)
	Players.PlayerAdded:Connect(watchCash)
	Players.PlayerRemoving:Connect(unwatchCash)
	for _, owner in Players:GetPlayers() do
		watchCash(owner)
	end
end

return table.freeze(MegaPop)
