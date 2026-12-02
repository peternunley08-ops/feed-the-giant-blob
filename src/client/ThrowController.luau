--!strict

local Startup = require(script.Parent.Startup)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local FeedMath = require(ReplicatedStorage.Shared.FeedMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WeatherMath = require(ReplicatedStorage.Shared.WeatherMath)
local FoodFx = require(script.Parent.FoodFx)
local DropsFx = require(script.Parent.DropsFx)
local SoundFx = require(script.Parent.SoundFx)

local ThrowController = {}
local GLOOP = Config.GreatGloop
local player = Players.LocalPlayer
local lastThrow = -math.huge

local function getArmCooldown(): number?
	local level = player:GetAttribute("ArmLevel")
	local base = Config.ArmCooldowns[if typeof(level) == "number" then level else 1]
	if not base then
		return nil
	end
	local weatherId = workspace:GetAttribute("Weather")
	return WeatherMath.EffectiveCooldown(
		base,
		if typeof(weatherId) == "string" then weatherId else nil
	)
end

local function addCooldownBar(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "ThrowCooldown"
	screen.ResetOnSpawn = false

	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 0, 43)
	track.Size = UDim2.new(0.92, 0, 0, 4)
	local trackLimit = Instance.new("UISizeConstraint")
	trackLimit.MaxSize = Vector2.new(400, 4)
	trackLimit.Parent = track
	track.BackgroundColor3 = Color3.fromRGB(24, 45, 31)
	track.BorderSizePixel = 0
	track.Visible = false
	track.Parent = screen

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(109, 232, 145)
	fill.BorderSizePixel = 0
	fill.Parent = track

	screen.Parent = playerGui
	RunService.RenderStepped:Connect(function()
		local cooldown = getArmCooldown() or Config.ArmCooldowns[1]
		local progress = math.clamp((os.clock() - lastThrow) / cooldown, 0, 1)
		if progress >= 1 then
			if track.Visible then
				track.Visible = false
			end
			return
		end
		track.Visible = true
		fill.Size = UDim2.fromScale(progress, 1)
	end)
end

local function addTouchButton(playerGui: PlayerGui, throwAt: (Vector2?) -> ())
	local function attach(jump: Instance)
		local frame = jump.Parent
		local screen = frame and frame.Parent
		if
			jump.Name ~= "JumpButton"
			or not jump:IsA("GuiButton")
			or not frame
			or not frame:IsA("GuiObject")
			or not screen
			or screen.Name ~= "TouchGui"
			or frame:FindFirstChild("ThrowButton")
		then
			return
		end

		local button = Instance.new("TextButton")
		button.Name = "ThrowButton"
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.BackgroundColor3 = Color3.fromRGB(39, 108, 64)
		button.TextColor3 = Color3.new(1, 1, 1)
		button.Font = Enum.Font.GothamBold
		button.Text = "THROW"
		button.TextScaled = true
		button.ZIndex = jump.ZIndex
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.28, 0)
		corner.Parent = button
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0.08, 0)
		padding.PaddingRight = UDim.new(0.08, 0)
		padding.Parent = button

		local function layout()
			local area = frame.AbsoluteSize
			if area.X <= 0 or area.Y <= 0 then
				button.Visible = false
				return
			end
			local size = jump.AbsoluteSize
			local offset = jump.AbsolutePosition - frame.AbsolutePosition
			local right = offset.X - size.X * 0.12
			local centerY = offset.Y + size.Y * 0.5
			local thumbstick = frame:FindFirstChild("DynamicThumbstickFrame")
			if thumbstick and thumbstick:IsA("GuiObject") and thumbstick.Visible then
				local zone = thumbstick.AbsolutePosition - frame.AbsolutePosition
				local zoneSize = thumbstick.AbsoluteSize
				if
					right > zone.X
					and right - size.X < zone.X + zoneSize.X
					and offset.Y + size.Y > zone.Y
					and offset.Y < zone.Y + zoneSize.Y
				then
					centerY = zone.Y - size.Y * 0.62
				end
			end
			button.Size = UDim2.fromScale(size.X / area.X, size.Y / area.Y)
			button.Position = UDim2.fromScale(right / area.X, centerY / area.Y)

			button.Visible = jump.Visible and size.X > 0 and size.Y > 0
		end

		local scale = Instance.new("UIScale")
		scale.Parent = button
		local pressedInput: InputObject? = nil
		button.InputBegan:Connect(function(input)
			if
				not pressedInput
				and (
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				)
			then
				pressedInput = input
				scale.Scale = 0.95
			end
		end)
		button.Activated:Connect(function()
			throwAt(nil)
		end)
		button.Parent = frame
		local connections = {
			RunService.RenderStepped:Connect(function()
				local cooldown = getArmCooldown()
				local remaining = if cooldown
					then math.clamp(1 - (os.clock() - lastThrow) / cooldown, 0, 1)
					else 0
				button.BackgroundTransparency = 0.65 * remaining
			end),
			UserInputService.InputEnded:Connect(function(input)
				if input == pressedInput then
					pressedInput = nil
					scale.Scale = 1
				end
			end),
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout),
			jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout),
			jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout),
			jump:GetPropertyChangedSignal("Visible"):Connect(layout),
		}
		local function trackThumbstick(child: Instance)
			if child.Name == "DynamicThumbstickFrame" and child:IsA("GuiObject") then
				for _, property in { "AbsolutePosition", "AbsoluteSize", "Visible" } do
					table.insert(
						connections,
						child:GetPropertyChangedSignal(property):Connect(layout)
					)
				end
				layout()
			end
		end
		table.insert(connections, frame.ChildAdded:Connect(trackThumbstick))
		local thumbstick = frame:FindFirstChild("DynamicThumbstickFrame")
		if thumbstick then
			trackThumbstick(thumbstick)
		end
		jump.Destroying:Connect(function()
			for _, connection in connections do
				connection:Disconnect()
			end
			button:Destroy()
		end)
		layout()
	end

	playerGui.DescendantAdded:Connect(attach)
	for _, descendant in playerGui:GetDescendants() do
		attach(descendant)
	end
end

-- The Great Gloop's mouth while it is awake (issue #80), else nil. The server decides.
local function awakeGloopMouth(): BasePart?
	if ReplicatedStorage:GetAttribute("GloopState") ~= "Awake" then
		return nil
	end
	local map = workspace:FindFirstChild("Map")
	local gloop = map and map:FindFirstChild("Gloop")
	local mouth = gloop and gloop:FindFirstChild("Mouth")
	return if mouth and mouth:IsA("BasePart") then mouth else nil
end

function ThrowController.Init()
	local remote = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "ThrowController"),
		RemoteNames.Throw,
		"ThrowController"
	)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end

	local playerGui = Startup.Wait(player, "PlayerGui", "ThrowController")
	if not playerGui or not playerGui:IsA("PlayerGui") then
		return
	end

	local pendingThrow: { point: Vector2?, expiresAt: number }? = nil
	local function throwAt(point: Vector2?)
		pendingThrow = nil
		local cooldown = getArmCooldown()
		local now = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not cooldown or not root or not root:IsA("BasePart") then
			return
		end

		local ownerId = player.UserId
		local nibbletBody: BasePart? = nil
		local camera = workspace.CurrentCamera
		if camera then
			local position = point or camera.ViewportSize / 2
			local ray = camera:ViewportPointToRay(position.X, position.Y)
			local rayLength = Config.FeedRange + (ray.Origin - root.Position).Magnitude
			local params = RaycastParams.new()
			local exclude: { Instance } = { root.Parent :: Model }
			local decor = workspace:FindFirstChild("BlobmasDecor")
			local village = if decor then decor:FindFirstChild("BlobmasVillage") else nil
			if village then
				table.insert(exclude, village)
			end
			params.FilterDescendantsInstances = exclude
			local hit = workspace:Raycast(ray.Origin, ray.Direction * rayLength, params)
			if point and hit and hit.Instance:HasTag("PopButton") then
				local prompt = hit.Instance:FindFirstChild("BlobPopPrompt")
				if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
					return
				end
			end
			-- Clicking a Surprise drop grabs it instead of throwing food.
			if point and hit and DropsFx.TryGrab(hit.Instance) then
				return
			end
			if hit then
				local nibblet = hit.Instance:FindFirstAncestor("Nibblet")
				if
					nibblet
					and nibblet:IsA("Model")
					and nibblet:HasTag("Nibblet")
					and not nibblet:GetAttribute("Shooed")
				then
					local body = nibblet:FindFirstChild("Body")
					local visitorOwnerId = nibblet:GetAttribute("OwnerUserId")
					if body and body:IsA("BasePart") and typeof(visitorOwnerId) == "number" then
						nibbletBody = body
						ownerId = visitorOwnerId
					end
				end
			end
			if not nibbletBody then
				local blob = hit and hit.Instance:FindFirstAncestor("Blob")
				local targetId = blob and blob:GetAttribute("OwnerUserId")
				if typeof(targetId) == "number" and FoodFx.FindBlob(targetId) == blob then
					ownerId = targetId
				end
			end
		end

		local targetBlob, mouth = FoodFx.FindBlob(ownerId)
		local targetBody = targetBlob and targetBlob:FindFirstChild("Body")
		-- Same reach rule as the server: FeedRange from the blob's surface (issue #280).
		local nearBlob = targetBody ~= nil
			and targetBody:IsA("BasePart")
			and FeedMath.NearBody(root.Position, targetBody, Config.FeedRange)
		local range = Config.FeedRange
		-- The awake Gloop wins when you are in its range and not aiming at a blob or a
		-- Nibblet you are near (so the THROW button works from anywhere on the plaza).
		local gloopMouth = if nibbletBody then nil else awakeGloopMouth()
		if gloopMouth and (gloopMouth.Position - root.Position).Magnitude <= GLOOP.Range then
			if ownerId == player.UserId and not nearBlob or not mouth then
				ownerId = GLOOP.TargetId
				mouth = gloopMouth
				range = GLOOP.Range
			end
		end
		if not mouth then
			return
		end
		local aim = (nibbletBody or mouth).Position - root.Position
		if aim.Magnitude == 0 then
			return
		end
		if now - lastThrow < cooldown then
			pendingThrow = { point = point, expiresAt = now + cooldown }
			return
		end
		lastThrow = now
		remote:FireServer(ownerId, aim.Unit)
		-- The server drops throws from out of range, so stay quiet for those.
		local inRange = if ownerId == GLOOP.TargetId or nibbletBody
			then aim.Magnitude <= range
			else nearBlob
		if inRange then
			SoundFx.Play("Throw")
		end
	end

	RunService.Heartbeat:Connect(function()
		local pending = pendingThrow
		if not pending then
			return
		end
		local cooldown = getArmCooldown()
		local now = os.clock()
		if not cooldown or now >= pending.expiresAt then
			pendingThrow = nil
		elseif now - lastThrow >= cooldown then
			throwAt(pending.point)
		end
	end)

	local function throwFromPointer(point: Vector2)
		local guiPoint = point - GuiService:GetGuiInset()
		for _, object in playerGui:GetGuiObjectsAtPosition(guiPoint.X, guiPoint.Y) do
			if object:IsA("GuiButton") or object:FindFirstAncestorWhichIsA("GuiButton") then
				pendingThrow = nil
				return
			end
		end
		local camera = workspace.CurrentCamera
		for _, name in { "BlobPopBillboard", "PopPadBillboard" } do
			local billboard = playerGui:FindFirstChild(name)
			if
				not camera
				or not billboard
				or not billboard:IsA("BillboardGui")
				or not billboard.Active
				or not billboard.Enabled
			then
				continue
			end
			local body = billboard.Adornee
			if body and body:IsA("BasePart") then
				local center, visible =
					camera:WorldToViewportPoint(body.Position + billboard.StudsOffsetWorldSpace)
				local delta = point - Vector2.new(center.X, center.Y)
				if
					visible
					and math.abs(delta.X) <= billboard.Size.X.Offset / 2
					and math.abs(delta.Y) <= billboard.Size.Y.Offset / 2
				then
					pendingThrow = nil
					return
				end
			end
		end
		throwAt(point)
	end

	-- A held Tool (the Snowball) owns clicks and taps through Tool.Activated, so they are not food throws.
	local function holdingTool(): boolean
		local character = player.Character
		return character ~= nil and character:FindFirstChildOfClass("Tool") ~= nil
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if holdingTool() then
				return
			end
			throwFromPointer(UserInputService:GetMouseLocation())
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			if holdingTool() then
				return -- R2 activates the held Tool instead
			end
			throwAt(nil)
		end
	end)
	UserInputService.TouchTap:Connect(function(positions, processed)
		if not processed and #positions == 1 and not holdingTool() then
			local inset = GuiService:GetGuiInset()
			throwFromPointer(positions[1] + inset)
		end
	end)
	addCooldownBar(playerGui)
	if UserInputService.TouchEnabled then
		addTouchButton(playerGui, throwAt)
	end
end

return table.freeze(ThrowController)
