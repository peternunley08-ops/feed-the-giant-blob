--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local FoodFx = require(script.Parent.FoodFx)
local CameraFx = require(script.Parent.Dopamine.CameraFx)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)

local folder = Startup.Wait(workspace, "SnackPiles", "SnackPiles")
local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "SnackPiles")
local request = Startup.Wait(remotes, RemoteNames.TargetSnackPile, "SnackPiles")
local reward = Startup.Wait(remotes, RemoteNames.SnackPileReward, "SnackPiles")
if
	not folder
	or not request
	or not request:IsA("RemoteEvent")
	or not reward
	or not reward:IsA("RemoteEvent")
then
	return
end

local cfg = Config.SnackPiles
type Layer = { part: BasePart, size: Vector3, offset: Vector3 }

-- A pile being eaten jumps on every hit and shrinks toward EmptyScale. The server only reports
-- health; sizes change on this client. A broken pile comes back as a fresh, full-size copy.
local function watchPile(pile: Instance)
	if not pile:IsA("BasePart") then
		return
	end
	local layers: { Layer }? = nil
	local ground = pile.Position - Vector3.yAxis * cfg.LayerHeight / 2
	local punching = false

	local function draw(scale: number, stretch: number)
		for _, layer in layers or {} do
			local offset = layer.offset * scale
			layer.part.Size = layer.size * scale
			layer.part.Position = ground + Vector3.new(offset.X, offset.Y * stretch, offset.Z)
		end
	end

	pile:GetAttributeChangedSignal("Health"):Connect(function()
		if not layers then
			-- Read on the first hit, when every layer has surely replicated.
			local found: { Layer } = {}
			for _, part in { pile :: Instance, table.unpack(pile:GetChildren()) } do
				if part:IsA("BasePart") then
					table.insert(
						found,
						{ part = part, size = part.Size, offset = part.Position - ground }
					)
				end
			end
			layers = found
		end
		local function restScale(): number
			local health = pile:GetAttribute("Health")
			local left = if typeof(health) == "number" then health else 1
			return cfg.EmptyScale + (1 - cfg.EmptyScale) * left
		end
		local eating = pile:GetAttribute("Health") ~= 1
		if punching then
			return -- the running punch reads the new health itself
		elseif not eating or PopImpact.ReducedMotion() then
			draw(restScale(), 1)
			return
		end
		punching = true
		local started = os.clock()
		while pile:IsDescendantOf(folder) do
			local t = (os.clock() - started) / cfg.PunchSeconds
			if t >= 1 then
				break
			end
			local kick = math.sin(t * math.pi) * cfg.PunchScale
			draw(restScale() * (1 + kick), 1 + kick)
			RunService.PreRender:Wait()
		end
		punching = false
		draw(restScale(), 1)
	end)
end
folder.ChildAdded:Connect(watchPile)
for _, pile in folder:GetChildren() do
	watchPile(pile)
end

-- Candy crumbs where the pile stood.
local function burst(position: Vector3)
	local at = Instance.new("Attachment")
	at.WorldPosition = position
	at.Parent = workspace.Terrain
	local crumbs = Instance.new("ParticleEmitter")
	crumbs.Rate = 0
	crumbs.Color = ColorSequence.new(Color3.fromRGB(255, 214, 122), Color3.fromRGB(255, 133, 192))
	crumbs.Size = NumberSequence.new(0.9, 0)
	crumbs.Lifetime = NumberRange.new(0.5, 0.9)
	crumbs.Speed = NumberRange.new(14, 24)
	crumbs.SpreadAngle = Vector2.new(70, 70)
	crumbs.Acceleration = Vector3.new(0, -50, 0)
	crumbs.LightEmission = 0.4
	crumbs.Parent = at
	crumbs:Emit(cfg.CrumbCount)
	task.delay(1.5, at.Destroy, at)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	local pile = prompt.Parent
	if
		player == Players.LocalPlayer
		and prompt.Name == "SnackPilePrompt"
		and pile
		and pile.Parent == folder
	then
		request:FireServer(pile.Name)
	end
end)

reward.OnClientEvent:Connect(function(position: Vector3, foodId: string, coins: number)
	SoundFx.Play(if coins > 0 then "CoinDing" else "BabySqueak", position)
	local blob, mouth = FoodFx.FindBlob(Players.LocalPlayer.UserId)
	if not blob or not mouth or PopImpact.ReducedMotion() then
		return
	end
	burst(position + Vector3.yAxis)
	CameraFx.Add(Config.CameraFx.PileBreak)
	local start = position + Vector3.yAxis * 2
	if coins <= 0 then
		FoodFx.FlyTo(start, foodId, mouth, 1, { blob = blob })
		return
	end

	local coin = Instance.new("Part")
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Config.MegaPop.CoinSize
	coin.Color = Config.MegaPop.CoinColor
	coin.Material = Enum.Material.Neon
	coin.Position = start + Vector3.xAxis
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanTouch = false
	coin.CanQuery = false
	coin.Parent = workspace
	FoodFx.FlyTo(start, foodId, mouth, 1, {
		blob = blob,
		onStep = function(point, progress)
			local offset = Vector3.xAxis * (1 - progress)
			coin.CFrame = CFrame.new(point + offset) * CFrame.Angles(0, progress * 9, 0)
			coin.Size = Config.MegaPop.CoinSize * (1 - progress * 0.75)
		end,
	})
	coin:Destroy()
end)
