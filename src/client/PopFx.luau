--!strict

local Startup = require(script.Parent.Startup)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Hud = require(script.Parent.HudController)
local SoundFx = require(script.Parent.SoundFx)

local player = Players.LocalPlayer
local random = Random.new()
local gold = Color3.fromRGB(255, 211, 65)
local PopFx = {}

local function burst(center: Vector3, height: number, isMine: boolean)
	SoundFx.Pop(center, isMine)
	local scale = math.clamp(height / 6, 1, 3)
	for index = 0, 42 do
		local coin = index > 26
		local flash = index == 0
		local piece = Instance.new("Part")
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanTouch = false
		piece.CanQuery = false
		piece.CastShadow = false
		piece.Material = Enum.Material.Neon
		piece.Color = if coin or flash then gold else Color3.fromHSV(random:NextNumber(), 0.7, 1)
		piece.Shape = if flash
			then Enum.PartType.Ball
			elseif coin then Enum.PartType.Cylinder
			else Enum.PartType.Block
		piece.Size = if coin then Vector3.new(0.2, 1.2, 1.2) else Vector3.new(0.6, 0.25, 1)
		if not flash then
			piece.Size *= scale
		end
		local spread = Vector3.new(random:NextNumber(-18, 18), 0, random:NextNumber(-18, 18))
			* scale
		local coinLanding = Vector3.new(center.X, math.max(1, center.Y - 12 * scale), center.Z)
			+ spread
		piece.Position = if coin
			then center + spread + Vector3.yAxis * random:NextNumber(10, 24) * scale
			else center
		piece.Parent = workspace
		local duration = if flash then 0.27 else random:NextNumber(0.55, 1.25)
		TweenService:Create(
			piece,
			TweenInfo.new(
				duration,
				if coin then Enum.EasingStyle.Quad else Enum.EasingStyle.Quart,
				if coin then Enum.EasingDirection.In else Enum.EasingDirection.Out
			),
			{
				CFrame = CFrame.new(
					if flash
						then center
						elseif coin then coinLanding
						else center + spread + Vector3.yAxis * random:NextNumber(2, 14) * scale
				) * CFrame.Angles(
					random:NextNumber(0, 6),
					random:NextNumber(0, 6),
					random:NextNumber(0, 6)
				),
				Size = if flash then Vector3.one * math.max(22, height * 0.5) else piece.Size,
				Transparency = 1,
			}
		):Play()
		Debris:AddItem(piece, duration)
	end
end

function PopFx.Init()
	local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "PopFx"), "BlobHUD", "PopFx")
	if not gui then
		return
	end
	local thrown = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "PopFx"),
		RemoteNames.FoodThrown,
		"PopFx"
	)
	if not thrown or not thrown:IsA("RemoteEvent") then
		return
	end
	thrown.OnClientEvent:Connect(function(thrower: Player, owner: Player, foodId: string)
		if thrower ~= player then
			return
		end
		local body = Hud.FindBlob(owner)
		if not body then
			return
		end
		for _, food in Config.Foods do
			if food.Id == foodId then
				-- FoodThrown carries the food ID, so display the base reward.
				local tier = player:GetAttribute("Tier") :: number? or 1
				local base = math.floor(food.Coins * BlobMath.CoinMultiplier(tier))
				local coins =
					math.round(if owner == player then base else base * Config.HelperCoinShare)
				local bubble = Instance.new("BillboardGui")
				local mouth = body.Parent and body.Parent:FindFirstChild("Mouth")
				local adornee = if mouth and mouth:IsA("BasePart") then mouth else body
				bubble.Adornee = adornee
				bubble.AlwaysOnTop = true
				bubble.Size = UDim2.fromOffset(100, 34)
				local camera = workspace.CurrentCamera
				local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
				bubble.StudsOffsetWorldSpace = right * random:NextNumber(-2, 2)
					+ Vector3.yAxis * (adornee.Size.Y / 2 + 2)
				bubble.Parent = gui
				local label = Hud.Label(bubble, "+" .. coins .. " Coins")
				label.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
				label.BackgroundTransparency = 0.2
				label.BorderSizePixel = 0
				label.TextColor3 = gold
				label.TextStrokeTransparency = 0.2
				TweenService:Create(bubble, TweenInfo.new(1), {
					StudsOffsetWorldSpace = bubble.StudsOffsetWorldSpace + Vector3.yAxis * 4,
				}):Play()
				TweenService:Create(label, TweenInfo.new(1), {
					BackgroundTransparency = 1,
					TextTransparency = 1,
					TextStrokeTransparency = 1,
				}):Play()
				Debris:AddItem(bubble, 1)
				SoundFx.Play("CoinDing")
				break
			end
		end
	end)

	local frozen: CFrame? = nil
	local freezeUntil = 0
	local framingOffset = Vector3.zero
	local localBody: BasePart? = nil
	local readyBlobs: { [Player]: { center: Vector3, height: number } } = {}
	local readyCamera: CFrame? = nil
	task.spawn(function()
		while gui.Parent do
			for _, owner in Players:GetPlayers() do
				local body = Hud.FindBlob(owner)
				if owner == player then
					localBody = body
				end
				local blob = body and body.Parent
				if body and blob and blob:GetAttribute("ReadyToPop") == true then
					local snapshot = readyBlobs[owner]
					if not snapshot or body.Size.Y >= snapshot.height then
						readyBlobs[owner] = { center = body.Position, height = body.Size.Y }
					end
				end
			end
			task.wait(0.1)
		end
	end)
	RunService:BindToRenderStep("BlobCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		if not camera or camera.CameraType ~= Enum.CameraType.Custom then
			framingOffset = Vector3.zero
			return
		end
		if frozen and os.clock() < freezeUntil then
			camera.CFrame = frozen
			return
		end

		local view = camera.CFrame
		local body = localBody
		local blob = body and body.Parent
		local scale = blob and blob:GetAttribute("Scale")
		if
			body
			and typeof(scale) == "number"
			and ((body.Position - camera.Focus.Position) * Vector3.new(1, 0, 1)).Magnitude
				<= Config.FeedRange
		then
			local blend = math.clamp((scale - 2) / 6, 0, 1)
			local vertical = math.rad(camera.FieldOfView / 2)
			local horizontal = math.atan(
				math.tan(vertical) * camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
			)
			local distance = body.Size.Y
				* 0.8
				/ math.tan(math.max(0.1, math.min(vertical, horizontal)))
			view = view:Lerp(
				CFrame.new(body.Position - view.LookVector * distance) * view.Rotation,
				blend
			)
		end
		-- Smooth the framing offset without smoothing the player's camera input.
		local offset = view.Position - camera.CFrame.Position
		framingOffset = framingOffset:Lerp(offset, 1 - math.exp(-10 * dt))

		local framed = camera.CFrame + framingOffset
		camera.CFrame = framed + Vector3.yAxis * math.max(0, 2 - framed.Position.Y)
		local snapshot = readyBlobs[player]
		if body and snapshot and body.Size.Y >= snapshot.height then
			readyCamera = camera.CFrame
		end
	end)

	local connections: { [Player]: RBXScriptConnection } = {}
	local function watch(owner: Player)
		local previous = owner:GetAttribute("Pops")
		connections[owner] = owner:GetAttributeChangedSignal("Pops"):Connect(function()
			local pops = owner:GetAttribute("Pops")
			local increased = typeof(previous) == "number"
				and typeof(pops) == "number"
				and pops > previous
			previous = pops
			if not increased then
				return
			end
			local snapshot = readyBlobs[owner]
			readyBlobs[owner] = nil
			if not snapshot then
				local body = Hud.FindBlob(owner)
				if not body then
					return
				end
				snapshot = { center = body.Position, height = body.Size.Y }
			end
			if owner == player then
				local camera = workspace.CurrentCamera
				frozen = readyCamera or (if camera then camera.CFrame else nil)
				if frozen then
					frozen += Vector3.yAxis * math.max(0, 2 - frozen.Position.Y)
				end
				readyCamera = nil
				freezeUntil = os.clock() + 0.1
				task.delay(0.1, burst, snapshot.center, snapshot.height, true)
			else
				burst(snapshot.center, snapshot.height, false)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(owner)
		readyBlobs[owner] = nil
		local connection = connections[owner]
		if connection then
			connection:Disconnect()
			connections[owner] = nil
		end
	end)
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
end

return table.freeze(PopFx)
