--!strict
-- The Mega POP: a 0.35 s wind-up, then a big burst, a screen shake and a bouncy coin number.
--
-- Client only and purely cosmetic. The server has already paid the coins and reset the blob
-- before any of this runs. The number shown is the payout the server confirmed for this
-- exact POP: the owner's PopPayout attribute, a "pops:payout" string set in one write. If
-- the pops part does not match this POP, the text says "POP!" with no number, so another
-- reward (or the next POP's amount) can never show up as these POP coins. PopFx calls MegaPop.Play when Pops goes up.
-- Numbers live in Config.MegaPop; budgets and shake math in Shared/MegaPopMath.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local MutationMath = require(ReplicatedStorage.Shared.MutationMath)
local BlobLife = require(script.Parent.BlobLife)
local Hud = require(script.Parent.HudController)
local MegaPopPieces = require(script.Parent.MegaPopPieces)
local PopCam = require(script.Parent.PopCam)
local SoundFx = require(script.Parent.SoundFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local CoinCounter = require(script.Parent.Dopamine.CoinCounter)

local Settings = Config.MegaPop
local mutationLooks = (Settings.Mutations :: any) :: { [string]: { Color: Color3, Label: string } }

local function effectScale(): number
	local endsAt = ReplicatedStorage:GetAttribute("MegaPopHourEndsAt")
	if typeof(endsAt) == "number" and endsAt > workspace:GetServerTimeNow() then
		return Config.MegaPopHour.EffectScale
	end
	return 1
end

-- What the blob looked like just before it popped (PopFx keeps this while it is full).
export type Snapshot = {
	center: Vector3,
	height: number,
	color: Color3,
	tier: number,
	mutation: string,
}
type Shake = { amplitude: number, startedAt: number, seed: number }

local MegaPop = {}

local random = Random.new()
local shakes: { Shake } = {}
local hudGui: Instance? = nil
local started = false

local TEXT_POP_SECONDS = 0.35
local TEXT_FADE_SHARE = 0.35
local DARK_STROKE = Color3.fromRGB(40, 24, 70)

-- Coins ---------------------------------------------------------------------------------

-- The confirmed payout for the POP that took the owner to `pops`, or nil if the server's
-- tag is for a different POP (or has not arrived).
local function payoutOf(owner: Player, pops: number): number?
	return MegaPopMath.PayoutFor(owner:GetAttribute("PopPayout"), pops)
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

local function showPayoff(owner: Player, snapshot: Snapshot, coins: number?, isMine: boolean)
	local gui = hudGui
	if not gui or not gui.Parent then
		return
	end
	local size = Settings.TextSize * (if isMine then 1 else Settings.OtherTextScale)
	local board: Instance
	local anchor: Attachment? = nil
	if isMine then
		-- World text can leave the viewport as the camera moves, especially on tall tiers.
		local card = Instance.new("Frame")
		card.Name = "PopReward"
		card.BackgroundTransparency = 1
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(0.5, 0.42)
		card.Size = UDim2.fromScale(0.56, 0.2)
		local cap = Instance.new("UISizeConstraint")
		cap.MaxSize = size
		cap.Parent = card
		card.Parent = gui
		board = card
	else
		local point = Instance.new("Attachment")
		point.Name = "MegaPopText"
		point.WorldPosition = snapshot.center + Vector3.yAxis * snapshot.height * 0.55
		point.Parent = workspace.Terrain
		anchor = point
		local billboard = Instance.new("BillboardGui")
		billboard.Adornee = point
		billboard.LightInfluence = 0
		billboard.MaxDistance = Settings.FarDistance
		billboard.Size = UDim2.fromOffset(size.X, size.Y)
		billboard.Parent = gui
		board = billboard
	end
	local scale = Instance.new("UIScale")
	local reduced = PopImpact.ReducedMotion()
	scale.Scale = if reduced then 1 else 0.2
	scale.Parent = board

	local subtitle, mutationColor = subtitleOf(owner, snapshot)
	local mainHeight = if subtitle == "" then 1 else 0.62
	local main, mainStroke = textLabel(
		board,
		if coins then "+" .. MegaPopMath.Commas(coins) .. " COINS!" else "POP!",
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
	if anchor then
		TweenService:Create(anchor, rise, {
			Position = anchor.Position + Vector3.yAxis * Settings.TextRise,
		}):Play()
	elseif not reduced then
		TweenService:Create(board, rise, { Position = UDim2.fromScale(0.5, 0.24) }):Play()
	end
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
		if anchor then
			anchor:Destroy()
		end
	end)
end

-- Camera shake --------------------------------------------------------------------------

local function addShake(amplitude: number)
	if amplitude <= 0 or not Settings.ShakeEnabled or PopImpact.ReducedMotion() then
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

local function burst(owner: Player, snapshot: Snapshot, isMine: boolean, pops: number)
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
		budget = MegaPopMath.Budget(snapshot.height, snapshot.tier, isMine, effectScale()),
		vacuum = isMine and Config.Dopamine.Enabled,
	})
	addShake(MegaPopMath.ShakeAmplitude(isMine, distance, snapshot.height))
	showPayoff(owner, snapshot, payoutOf(owner, pops), isMine)
end

-- Wind-up now, burst in Config.MegaPop.WindUpSeconds. `pops` is the owner's new Pops count.
function MegaPop.Play(owner: Player, snapshot: Snapshot, isMine: boolean, pops: number)
	local body = Hud.FindBlob(owner)
	local model = body and body.Parent
	if model and model:IsA("Model") then
		BlobLife.WindUp(model, Settings.WindUpSeconds)
	end
	if isMine then
		PopCam.Play(snapshot.center, snapshot.height, snapshot.tier, pops)
		SoundFx.WindUp(Settings.WindUpSeconds)
	end
	local hitStop = if Config.Dopamine.Enabled then Config.Dopamine.HitStop else 0
	if isMine and Config.Dopamine.Enabled then
		CoinCounter.Hold(Settings.WindUpSeconds + hitStop + Config.Dopamine.CoinBounceSeconds)
	end
	local character = owner.Character
	task.delay(Settings.WindUpSeconds, function()
		if hitStop > 0 then
			if isMine then
				SoundFx.HitStop(hitStop)
			end
			task.wait(hitStop)
		end
		if isMine and Config.Dopamine.Enabled then
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if
				character
				and owner.Character == character
				and character.Parent
				and humanoid
				and humanoid.Health > 0
			then
				PopImpact.Play()
			end
			CoinCounter.Hold(Config.Dopamine.CoinBounceSeconds)
		end
		burst(owner, snapshot, isMine, pops)
	end)
end

-- The Great Gloop's server-wide POP (issue #80): one giant burst everyone sees, a hard
-- shake and "THE GLOOP POPPED!". GloopFx swells the statue for the wind-up.
function MegaPop.PlayGloop(center: Vector3, height: number, color: Color3)
	SoundFx.WindUp(Settings.WindUpSeconds)
	task.delay(Settings.WindUpSeconds, function()
		-- The piece loop usually starts with the HUD. Start it here too, so a Gloop POP
		-- still bursts if it lands before that.
		MegaPopPieces.Init()
		SoundFx.Pop(center, true)
		MegaPopPieces.Burst({
			center = center,
			height = height,
			tier = #Config.BlobTiers,
			gooColor = color,
			budget = MegaPopMath.GloopBudget(),
		})
		addShake(Settings.MaxShake)
		local gui = hudGui
		if not gui or not gui.Parent then
			return
		end
		local anchor = Instance.new("Attachment")
		anchor.Name = "GloopPopText"
		anchor.WorldPosition = center + Vector3.yAxis * height * 0.6
		anchor.Parent = workspace.Terrain
		local board = Instance.new("BillboardGui")
		board.Adornee = anchor
		board.Size = UDim2.fromOffset(Settings.TextSize.X * 1.4, Settings.TextSize.Y)
		board.AlwaysOnTop = true
		board.LightInfluence = 0
		board.Parent = gui
		textLabel(board, "THE GLOOP POPPED!", Settings.TextColor, 0, 1)
		task.delay(Settings.TextSeconds * 2, function()
			board:Destroy()
			anchor:Destroy()
		end)
	end)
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
end

return table.freeze(MegaPop)
