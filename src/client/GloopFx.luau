--!strict
-- The Great Gloop statue comes alive (issue #80), in the BlobLife style: it breathes, blinks,
-- opens its eyes and mouth when it wakes, watches you, chomps each food that lands, swells
-- and trembles as the bar fills, and either POPs (MegaPop.PlayGloop) or burps and naps.
--
-- Client only and purely cosmetic. The server owns the state (ReplicatedStorage Gloop*
-- attributes, written by server/GreatGloop) and never moves these parts, so this module can
-- change the statue's mesh and mouth on this client only. The plaza sign text is set here too.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local GloopMath = require(ReplicatedStorage.Shared.GloopMath)
local GloopYawnTweens = require(ReplicatedStorage.Shared.GloopYawnTweens)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Schedule = require(ReplicatedStorage.Shared.Schedule)
local FoodFx = require(script.Parent.FoodFx)
local MegaPop = require(script.Parent.MegaPop)
local SoundFx = require(script.Parent.SoundFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SuperBite = require(script.Parent.Dopamine.SuperBite)
local Startup = require(script.Parent.Startup)

local GloopFx = {}

local settings = Config.GreatGloop
local fx = settings.Fx
local TAU = 2 * math.pi
-- The bar swells the Gloop by up to FILL_SWELL; it trembles once it is FULL_TREMBLE full.
local FILL_SWELL, FULL_TREMBLE = 0.12, 0.8
local MOUTH_SLEEP, MOUTH_AWAKE = Vector3.new(6, 3, 1), Vector3.new(14, 10, 1)
local MOUTH_YAWN = Vector3.new(22, 17, 1)
local EYE_SIZE, PUPIL_SIZE = 8, 3.6
local FOOD_SCALE = 2.5
local FACE_CLEARANCE = 0.25 -- studs beyond the body at each feature's center

local random = Random.new()
local player = Players.LocalPlayer

type FacePart = {
	part: BasePart,
	mesh: SpecialMesh?,
	offset: Vector3,
}

type Rig = {
	body: BasePart,
	mesh: SpecialMesh,
	yawnWide: NumberValue,
	yawnSquash: NumberValue,
	mouth: BasePart,
	faceParts: { FacePart },
	closedEyes: { BasePart },
	closedEyeCenters: { CFrame },
	whites: { Part },
	pupils: { Part },
	eyeCenters: { CFrame },
	snore: TextLabel?,
	sign: TextLabel?,
}

local rig: Rig? = nil
local open = 0 -- 0 = eyes shut, 1 = wide open (eased)
local chomp = 0
local blinkAt = 0
local burpAt = -math.huge
local hideFrom = 0
local hiddenUntil = 0
local regrowAt = -math.huge
local lastState = ""
local yawnTweens: { Tween } = {}
local yawnToken = 0

local function state(): string
	local value = ReplicatedStorage:GetAttribute("GloopState")
	return if typeof(value) == "string" then value else "Sleeping"
end

local function number(name: string): number
	local value = ReplicatedStorage:GetAttribute(name)
	return if typeof(value) == "number" and value == value then value else 0
end

local function ball(size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function part(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function build(model: Model): Rig?
	local body, mouth = part(model, "Body"), part(model, "Mouth")
	local left, right = part(model, "LeftEye"), part(model, "RightEye")
	local mesh = body and body:FindFirstChildOfClass("SpecialMesh")
	if not body or not mesh or not mouth or not left or not right then
		return nil
	end
	local faceParts: { FacePart } = {}
	for _, name in { "Mouth", "Belly", "LeftCheek", "RightCheek" } do
		local extra = part(model, name)
		if extra then
			local faceMesh = extra:FindFirstChildOfClass("SpecialMesh")
			table.insert(faceParts, {
				part = extra,
				mesh = faceMesh,
				offset = if faceMesh then faceMesh.Offset else Vector3.zero,
			})
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "GloopEyes"
	folder.Parent = workspace
	local whites, pupils, centers = {}, {}, {}
	for _, eye in { left, right } do
		-- Open eyes sit a little higher than the sleepy lines and face forward.
		table.insert(centers, CFrame.new(eye.Position + Vector3.new(0, 1, 0.5)))
		table.insert(whites, ball(Vector3.new(EYE_SIZE, EYE_SIZE, 2), Color3.new(1, 1, 1), folder))
		table.insert(pupils, ball(Vector3.one * PUPIL_SIZE, Color3.fromRGB(30, 15, 45), folder))
	end
	local zzz = model:FindFirstChild("Zzz")
	local snore = zzz and zzz:FindFirstChild("Label", true)
	local plaza = model.Parent and model.Parent:FindFirstChild("Plaza")
	local wakeSign = plaza and plaza:FindFirstChild("WakeSign")
	local sign = wakeSign and wakeSign:FindFirstChild("Label", true)
	local yawnWide = Instance.new("NumberValue")
	yawnWide.Name = "GloopYawnWide"
	yawnWide.Parent = body
	local yawnSquash = Instance.new("NumberValue")
	yawnSquash.Name = "GloopYawnSquash"
	yawnSquash.Parent = body
	return {
		body = body,
		mesh = mesh,
		yawnWide = yawnWide,
		yawnSquash = yawnSquash,
		mouth = mouth,
		faceParts = faceParts,
		closedEyes = { left, right },
		closedEyeCenters = { left.CFrame, right.CFrame },
		whites = whites,
		pupils = pupils,
		eyeCenters = centers,
		snore = if snore and snore:IsA("TextLabel") then snore else nil,
		sign = if sign and sign:IsA("TextLabel") then sign else nil,
	}
end

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return ("%d:%02d"):format(whole // 60, whole % 60)
end

-- "Top helpers: Ana, Bo, Cy" from the last round, or "" if there were none.
local function topHelpers(): string
	local raw = ReplicatedStorage:GetAttribute("GloopTopJson")
	local ok, rows = pcall(function(): any
		return HttpService:JSONDecode(if typeof(raw) == "string" then raw else "[]")
	end)
	if not ok or typeof(rows) ~= "table" then
		return ""
	end
	local names: { string } = {}
	for index = 1, math.min(3, #rows) do
		local row = rows[index]
		if typeof(row) == "table" and typeof(row.n) == "string" then
			table.insert(names, row.n)
		end
	end
	return if #names > 0 then "Top helpers: " .. table.concat(names, ", ") else ""
end

local function signText(current: string, now: number): string
	if current == "Awake" then
		local percent = GloopMath.Percent(number("GloopFill"), number("GloopGoal"))
		return ("FEED THE GLOOP! %d%%  %s"):format(percent, clock(number("GloopEndsAt") - now))
	elseif current == "Popped" then
		return "THE GLOOP POPPED! Thank you!"
	end
	local wakesAt = number("GloopWakesAt")
	local left = Schedule.FormatCountdown(wakesAt - now) or "0s"
	local line = ("The Great Gloop wakes at %s! (%s)"):format(GloopMath.MinuteLabel(wakesAt), left)
	local helpers = topHelpers()
	return if helpers ~= "" then line .. "\n" .. helpers else line
end

local function bodyScale(awake: boolean, now: number, hidden: boolean): Vector3
	if hidden then
		return Vector3.one * 0.01
	end
	local breath, swell = fx.SleepBreathSeconds, fx.SleepSwell
	if awake then
		breath, swell = fx.AwakeBreathSeconds, fx.AwakeSwell
	end
	local fullness = if awake
		then math.clamp(number("GloopFill") / math.max(1, number("GloopGoal")), 0, 1)
		else 0
	local grow = 1 + swell * math.sin(now / breath * TAU) + FILL_SWELL * fullness
	if regrowAt > 0 and now >= regrowAt then
		grow *= 0.2 + 0.8 * math.clamp((now - regrowAt) / fx.PopRegrowSeconds, 0, 1)
	end
	local tremble = if fullness > FULL_TREMBLE
		then (fullness - FULL_TREMBLE) * 0.15 * math.sin(now * fx.TrembleFrequency)
		else 0
	local burp = now - burpAt
	local burpSquash = if burp < fx.BurpSeconds
		then math.sin(burp / fx.BurpSeconds * math.pi) * 0.1
		else 0
	local r = rig
	local yawnSquash = if r then r.yawnSquash.Value else 0
	local squash = chomp + burpSquash + yawnSquash
	return Vector3.new(grow * (1 + squash + tremble), grow * (1 - squash), grow * (1 + squash))
end

local function trackYawnTween(tween: Tween)
	table.insert(yawnTweens, tween)
	tween.Completed:Once(function()
		local index = table.find(yawnTweens, tween)
		if index then
			table.remove(yawnTweens, index)
		end
	end)
	tween:Play()
end

local function cancelYawn()
	yawnToken += 1
	local active = GloopYawnTweens.detachActive(yawnTweens)
	for _, tween in active do
		tween:Cancel()
	end
	if rig then
		rig.yawnWide.Value = 0
		rig.yawnSquash.Value = 0
	end
end

local function playYawn(r: Rig)
	cancelYawn()
	local token = yawnToken
	trackYawnTween(
		TweenService:Create(
			r.yawnWide,
			TweenInfo.new(fx.YawnOpenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Value = 1 }
		)
	)
	trackYawnTween(
		TweenService:Create(
			r.yawnSquash,
			TweenInfo.new(fx.YawnOpenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Value = fx.YawnSquash }
		)
	)
	task.delay(fx.YawnOpenSeconds + fx.YawnHoldSeconds, function()
		if token ~= yawnToken or state() ~= "Awake" then
			return
		end
		trackYawnTween(
			TweenService:Create(
				r.yawnWide,
				TweenInfo.new(
					fx.YawnSettleSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.InOut
				),
				{ Value = 0 }
			)
		)
		trackYawnTween(
			TweenService:Create(
				r.yawnSquash,
				TweenInfo.new(
					fx.YawnSettleSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.InOut
				),
				{ Value = 0 }
			)
		)
	end)
	SoundFx.Play("Boing", r.mouth.Position, fx.YawnSoundVolume, fx.YawnSoundSpeed)
end

-- Solve the scaled body's ellipsoid for its front (+Z) at the feature's X and Y.
local function faceOffset(bodyFrame: CFrame, radii: Vector3, position: Vector3): Vector3
	local point = bodyFrame:PointToObjectSpace(position)
	local radial = (point.X / radii.X) ^ 2 + (point.Y / radii.Y) ^ 2
	local surface = radii.Z * math.sqrt(math.max(0, 1 - radial))
	local push = math.max(0, surface + FACE_CLEARANCE - point.Z)
	return bodyFrame:VectorToWorldSpace(Vector3.new(0, 0, push))
end

local function renderEyes(r: Rig, radii: Vector3, awake: boolean, now: number, hidden: boolean)
	if awake and now >= blinkAt then
		blinkAt = now + random:NextNumber(fx.BlinkInterval.Min, fx.BlinkInterval.Max)
	end
	local blinking = awake and blinkAt - now < fx.BlinkSeconds
	local eyeOpen = if blinking or hidden then 0 else open
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.Position else r.body.Position + Vector3.zAxis * 50
	local bodyFrame = r.body.CFrame
	for index, restCenter in r.eyeCenters do
		local center = restCenter + faceOffset(bodyFrame, radii, restCenter.Position)
		local closedCenter = r.closedEyeCenters[index]
		local closedEye = r.closedEyes[index]
		closedEye.CFrame = closedCenter + faceOffset(bodyFrame, radii, closedCenter.Position)
		local white, pupil = r.whites[index], r.pupils[index]
		white.Transparency = 1 - eyeOpen
		pupil.Transparency = 1 - eyeOpen
		white.Size = Vector3.new(EYE_SIZE, math.max(0.2, EYE_SIZE * eyeOpen), 2)
		white.CFrame = center
		local toward = look - center.Position
		local flat = Vector3.new(toward.X, toward.Y * 0.5, math.max(toward.Z, 1)).Unit
		local pupilCenter = center + Vector3.new(flat.X * 1.8, flat.Y * 1.8, 1.2)
		pupil.CFrame = pupilCenter + faceOffset(bodyFrame, radii, pupilCenter.Position)
		closedEye.LocalTransparencyModifier = if hidden then 1 else eyeOpen
	end
end

local function render(r: Rig, now: number, dt: number)
	local current = state()
	local windingUp = current == "Popped" and now < hideFrom
	local awake = current == "Awake" or windingUp
	open += ((if awake then 1 else 0) - open) * (1 - math.exp(-fx.EyeEase * dt))
	chomp *= math.exp(-fx.ChompDecay * dt)
	local hidden = now >= hideFrom and now < hiddenUntil

	local scale = bodyScale(awake, now, hidden)
	r.mesh.Scale = scale
	local radii = r.body.Size * scale * 0.5
	local bodyFrame = r.body.CFrame
	r.body.LocalTransparencyModifier = if hidden then 1 else 0
	local awakeMouth = MOUTH_SLEEP:Lerp(MOUTH_AWAKE, open)
	local yawnMix = r.yawnWide.Value
	r.mouth.Size = awakeMouth:Lerp(MOUTH_YAWN, yawnMix) * (1 + chomp * 2)
	for _, feature in r.faceParts do
		local partFrame = feature.part.CFrame
		local mesh = feature.mesh
		if mesh then
			-- Offset the visible mesh so the mouth part stays at the throw target.
			local center = partFrame:PointToWorldSpace(feature.offset)
			local push = faceOffset(bodyFrame, radii, center)
			mesh.Offset = feature.offset + partFrame:VectorToObjectSpace(push)
		end
		feature.part.LocalTransparencyModifier = if hidden then 1 else 0
	end
	renderEyes(r, radii, awake, now, hidden)

	if r.snore then
		r.snore.Visible = not awake and not hidden
		r.snore.Text = if current == "Napping" then "So full... nap time" else "Z z z"
	end
	if r.sign then
		local text = signText(current, workspace:GetServerTimeNow())
		if r.sign.Text ~= text then
			r.sign.Text = text
		end
	end
end

local function onStateChanged(r: Rig)
	local current = state()
	if current == lastState then
		return
	end
	local previous = lastState
	lastState = current
	local now = os.clock()
	if current ~= "Awake" then
		cancelYawn()
	end
	if current == "Awake" then
		if previous ~= "Awake" and previous ~= "" then
			playYawn(r)
		end
		SoundFx.Play("TierFanfare")
		blinkAt = now + fx.FirstBlinkSeconds
	elseif current == "Popped" and previous == "Awake" then
		MegaPop.PlayGloop(r.body.Position, settings.PopHeight, r.body.Color)
		hideFrom = now + Config.MegaPop.WindUpSeconds
		hiddenUntil = hideFrom + fx.PopHideSeconds
		regrowAt = hiddenUntil
		chomp = if PopImpact.ReducedMotion() then 0 else 0.25 -- wind-up swell
	elseif current == "Napping" and previous == "Awake" then
		burpAt = now
		SoundFx.Play("Boing", r.mouth.Position, 1.5, 0.45)
	end
end

local function onFed(thrower: any, foodId: any, hits: number?, crit: boolean?)
	local r = rig
	if
		not r
		or typeof(thrower) ~= "Instance"
		or not thrower:IsA("Player")
		or typeof(foodId) ~= "string"
	then
		return
	end
	local character = thrower.Character
	local hand = character
		and (
			character:FindFirstChild("RightHand")
			or character:FindFirstChild("Right Arm")
			or character:FindFirstChild("HumanoidRootPart")
		)
	if not hand or not hand:IsA("BasePart") then
		return
	end
	if FoodFx.FlyTo(hand.Position, foodId, r.mouth, FOOD_SCALE) then
		chomp = math.max(chomp, fx.ChompSquash)
		local isMine = thrower == player
		SoundFx.Chomp(r.mouth.Position, isMine, if isMine then hits else nil)
		if Config.Dopamine.Enabled and isMine and crit then
			SuperBite.Play(r.mouth.Position)
		end
	end
end

function GloopFx.Init()
	local map = Startup.Wait(workspace, "Map", "GloopFx")
	local model = map and Startup.Wait(map, "Gloop", "GloopFx")
	if not model or not model:IsA("Model") then
		return
	end
	for _, name in { "Body", "Mouth", "LeftEye", "RightEye" } do
		if not model:WaitForChild(name, 30) then
			warn("[GloopFx] Gloop." .. name .. " is missing.")
			return
		end
	end
	local built = build(model)
	if not built then
		return
	end
	rig = built
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "GloopFx")
	local fed = remotes and Startup.Wait(remotes, RemoteNames.GloopFed, "GloopFx")
	if fed and fed:IsA("RemoteEvent") then
		fed.OnClientEvent:Connect(onFed)
	end
	lastState = state()
	if lastState == "Awake" then
		open = 1
	end
	ReplicatedStorage:GetAttributeChangedSignal("GloopState"):Connect(function()
		onStateChanged(built)
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		render(built, os.clock(), dt)
	end)
end

return table.freeze(GloopFx)
