--!strict

local Startup = require(script.Parent.Startup)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local FeedMath = require(ReplicatedStorage.Shared.FeedMath)
local FeedTimingMath = require(ReplicatedStorage.Shared.FeedTimingMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WeatherMath = require(ReplicatedStorage.Shared.WeatherMath)
local ArmMoves = require(script.Parent.ArmMoves)
local FoodFx = require(script.Parent.FoodFx)
local DropsFx = require(script.Parent.DropsFx)
local SoundFx = require(script.Parent.SoundFx)
local UiStyle = require(script.Parent.UiStyle)
local FloatLabel = require(script.Parent.Dopamine.FloatLabel)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

local ThrowController = {}
local GLOOP = Config.GreatGloop
local FEEDBACK = Config.ThrowFeedback
local player = Players.LocalPlayer
local lastThrow = -math.huge
local timingUntil = -math.huge

-- Pure throttle check for out-of-range throw feedback (issue #288).
function ThrowController.ShouldNotifyTooFar(
	lastShownAt: number,
	now: number,
	cooldown: number
): boolean
	return now - lastShownAt >= cooldown
end

-- Pure visibility check for the temporary arrow pointing back to the player's own blob.
function ThrowController.ShouldShowGuide(
	guideUntil: number,
	now: number,
	nearOwnBlob: boolean,
	hasTarget: boolean
): boolean
	return hasTarget and not nearOwnBlob and now < guideUntil
end

-- Pure hold-to-feed check: a held press throws again once the arm cooldown is ready, and
-- stops while the Roblox menu is open. The server still checks every throw.
function ThrowController.ShouldHoldThrow(
	held: boolean,
	menuOpen: boolean,
	sinceLastThrow: number,
	cooldown: number
): boolean
	return held and not menuOpen and sinceLastThrow >= cooldown
end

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

-- The meter guides the next few shots. It never sends a time or a hit decision.
local function addTimingMeter(screen: ScreenGui): (number, boolean) -> ()
	local timing = Config.BerryBay
	local rail = Instance.new("Frame")
	rail.Name = "FeedTiming"
	rail.AnchorPoint = Vector2.new(0.5, 0)
	rail.Position = UDim2.new(0.5, 0, 0.5, 51)
	rail.Size = UDim2.fromOffset(138, 10)
	rail.BackgroundColor3 = Color3.fromRGB(23, 49, 78)
	rail.Visible = false
	rail.Parent = screen
	UiStyle.Round(rail)

	local gold = Instance.new("Frame")
	gold.AnchorPoint = Vector2.new(0.5, 0.5)
	gold.Position = UDim2.fromScale(0.5, 0.5)
	gold.Size = UDim2.fromScale(timing.Window / timing.Period, 1)
	gold.BackgroundColor3 = Color3.fromRGB(255, 207, 53)
	gold.BorderSizePixel = 0
	gold.Parent = rail
	UiStyle.Round(gold, 3)

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(7, 18)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.Parent = rail
	UiStyle.Round(dot)
	local outline = Instance.new("UIStroke")
	outline.Color = rail.BackgroundColor3
	outline.Thickness = 2
	outline.Parent = dot

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, 14)
	label.Size = UDim2.new(1, 0, 0, 18)
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextSize = 13
	label.Parent = rail

	local hint = "Gold = +"
		.. timing.BonusCoins
		.. (if timing.BonusCoins == 1 then " coin" else " coins")
	local checkedUntil = -math.huge
	return function(now: number, ready: boolean)
		if now > timingUntil or GuiService.MenuIsOpen or timing.BonusCoins <= 0 then
			if rail.Visible then
				rail.Visible = false
			end
			return
		end
		local mass, goal = player:GetAttribute("Mass"), player:GetAttribute("PopMass")
		if typeof(mass) == "number" and typeof(goal) == "number" and mass >= goal then
			timingUntil = -math.huge
			rail.Visible = false
			return
		end
		if not rail.Visible or checkedUntil ~= timingUntil then
			checkedUntil = timingUntil
			local ok, quality = pcall(function()
				local settings = UserSettings():GetService("UserGameSettings") :: UserGameSettings
				return settings.SavedQualityLevel.Value
			end)
			dot.Visible = ok and (quality == 0 or quality >= 3) and not PopImpact.ReducedMotion()
			rail.Visible = true
		end
		local time = workspace:GetServerTimeNow()
		local perfect = ready and FeedTimingMath.InGold(time)
		if dot.Visible then
			dot.Position = UDim2.fromScale(FeedTimingMath.Cursor(time), 0.5)
		end
		label.Text = if perfect then "THROW NOW!" else hint
		label.TextColor3 = if perfect then gold.BackgroundColor3 else Color3.new(1, 1, 1)
	end
end

local function addCooldownBar(playerGui: PlayerGui)
	local screen = Instance.new("ScreenGui")
	screen.Name = "ThrowCooldown"
	screen.ResetOnSpawn = false

	-- Just under the screen centre: the HUD pills have no free gap between them (#401).
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 0.5, 36)
	track.Size = UDim2.fromOffset(84, 6)
	track.BackgroundColor3 = Color3.fromRGB(24, 45, 31)
	track.BorderSizePixel = 0
	track.Visible = false
	track.Parent = screen
	UiStyle.Round(track)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(109, 232, 145)
	fill.BorderSizePixel = 0
	fill.Parent = track
	UiStyle.Round(fill)

	screen.Parent = playerGui
	local updateTiming = addTimingMeter(screen)
	RunService.RenderStepped:Connect(function()
		local cooldown = getArmCooldown() or Config.ArmCooldowns[1]
		local now = os.clock()
		local progress = math.clamp((now - lastThrow) / cooldown, 0, 1)
		updateTiming(now, progress >= 1)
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

local function addTouchButton(
	playerGui: PlayerGui,
	throwAt: (Vector2?) -> boolean,
	holdFrom: (InputObject) -> (),
	onButton: (TextButton, boolean) -> ()
)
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
		button.Text = "THROW"
		button.ZIndex = jump.ZIndex
		UiStyle.Candy(button, "green")
		UiStyle.Round(button)
		local face = button:FindFirstChild("Face")
		if face and face:IsA("TextLabel") then
			local padding = Instance.new("UIPadding")
			padding.PaddingLeft = UDim.new(0.1, 0)
			padding.PaddingRight = UDim.new(0.1, 0)
			padding.Parent = face
		end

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

		-- Touch and mouse presses throw at once and keep throwing while held (hold-to-feed).
		button.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
				if throwAt(nil) then
					holdFrom(input)
				end
			end
		end)
		-- Gamepad selection presses still throw once through Activated.
		button.Activated:Connect(function(input)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
				throwAt(nil)
			end
		end)
		button.Parent = frame
		onButton(button, true)
		local connections = {
			RunService.RenderStepped:Connect(function()
				local cooldown = getArmCooldown()
				local remaining = if cooldown
					then math.clamp(1 - (os.clock() - lastThrow) / cooldown, 0, 1)
					else 0
				button.BackgroundTransparency = 0.55 * remaining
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
			onButton(button, false)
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

-- Temporary arrow beam and marker toward the player's own blob after an out-of-range throw.
local function makeBlobGuide(playerGui: PlayerGui)
	local from = Instance.new("Attachment")
	from.Name = "ThrowGuideFrom"
	from.Parent = workspace.Terrain

	local to = Instance.new("Attachment")
	to.Name = "ThrowGuideTo"
	to.Parent = workspace.Terrain

	local beam = Instance.new("Beam")
	beam.Name = "ThrowGuideBeam"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 222, 96))
	beam.LightEmission = 0.6
	beam.Width0 = FEEDBACK.BeamWidth
	beam.Width1 = 0
	beam.Enabled = false
	beam.Parent = to

	local marker = Instance.new("BillboardGui")
	marker.Name = "ThrowBlobGuide"
	marker.Adornee = to
	marker.AlwaysOnTop = true
	marker.ResetOnSpawn = false
	marker.Size = UDim2.fromOffset(FEEDBACK.MarkerSize.X, FEEDBACK.MarkerSize.Y)
	marker.StudsOffsetWorldSpace = Vector3.new(0, FEEDBACK.MarkerLift, 0)
	marker.Enabled = false
	marker.Parent = playerGui

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.Text = FEEDBACK.MarkerText
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 226, 106)
	label.TextStrokeColor3 = UiStyle.Ink
	label.TextStrokeTransparency = 0
	label.Parent = marker

	return from, to, beam, marker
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

	local guideFrom, guideTo, guideBeam, guideMarker = makeBlobGuide(playerGui)
	local touchButton: TextButton? = nil
	local wobbleToken = 0
	local lastTooFar = -math.huge
	local guideUntil = 0

	local function wobbleTouchButton()
		local button = touchButton
		if not button or not button.Parent or PopImpact.ReducedMotion() then
			return
		end
		wobbleToken += 1
		local token = wobbleToken
		task.spawn(function()
			for _, angle in FEEDBACK.WobbleAngles do
				if token ~= wobbleToken or not button.Parent then
					return
				end
				button.Rotation = angle
				task.wait(FEEDBACK.WobbleStepSeconds)
			end
			if token == wobbleToken and button.Parent then
				button.Rotation = 0
			end
		end)
	end

	local function notifyTooFar(root: BasePart, now: number)
		-- The tutorial already draws its own beam to the blob; don't stack a second one.
		if player:GetAttribute("TutorialDone") ~= false then
			guideUntil = now + FEEDBACK.GuideSeconds
		end
		if not ThrowController.ShouldNotifyTooFar(lastTooFar, now, FEEDBACK.CooldownSeconds) then
			return
		end
		lastTooFar = now
		FloatLabel.Show(root.Position, FEEDBACK.TooFarText, Color3.new(1, 1, 1))
		SoundFx.PlayIfQuiet("NoCoins", FEEDBACK.CooldownSeconds)
		wobbleTouchButton()
	end

	local pendingThrow: { point: Vector2?, expiresAt: number }? = nil
	local function throwAt(point: Vector2?): boolean
		pendingThrow = nil
		local cooldown = getArmCooldown()
		local now = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not cooldown or not root or not root:IsA("BasePart") then
			return false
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
					return false
				end
			end
			-- Clicking a Surprise drop grabs it instead of throwing food.
			if point and hit and DropsFx.TryGrab(hit.Instance) then
				return false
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
			return false -- your blob hasn't spawned yet; "too far" would be wrong
		end
		local aim = (nibbletBody or mouth).Position - root.Position
		if aim.Magnitude == 0 then
			return false
		end
		if now - lastThrow < cooldown then
			pendingThrow = { point = point, expiresAt = now + cooldown }
			return true
		end
		lastThrow = now
		remote:FireServer(ownerId, aim.Unit)
		-- The server rejects out-of-range throws; tell the player instead of staying silent.
		local inRange = if ownerId == GLOOP.TargetId or nibbletBody
			then aim.Magnitude <= range
			else nearBlob
		timingUntil = if inRange
				and ownerId == player.UserId
				and not nibbletBody
			then now + 2 * Config.BerryBay.Period
			else -math.huge
		if inRange then
			SoundFx.Play("Throw")
			ArmMoves.Throw(player)
			guideUntil = 0
		elseif ownerId == player.UserId and not nibbletBody then
			notifyTooFar(root, now) -- "walk to your blob" only fits throws aimed at your own blob
		end
		return true
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if guideUntil > 0 or guideBeam.Enabled or guideMarker.Enabled then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local ownBlob, ownMouth = FoodFx.FindBlob(player.UserId)
			local ownBody = ownBlob and ownBlob:FindFirstChild("Body")
			local hasRoot = root ~= nil and root:IsA("BasePart")
			local nearOwnBlob = hasRoot
				and ownBody ~= nil
				and ownBody:IsA("BasePart")
				and FeedMath.NearBody((root :: BasePart).Position, ownBody, Config.FeedRange)
			if
				ThrowController.ShouldShowGuide(
					guideUntil,
					now,
					nearOwnBlob,
					hasRoot and ownMouth ~= nil
				)
			then
				guideFrom.WorldPosition = (root :: BasePart).Position
				guideTo.WorldPosition = (ownMouth :: BasePart).Position
				local bob = if PopImpact.ReducedMotion()
					then 0
					else math.sin(now * 5) * FEEDBACK.MarkerBob
				guideMarker.StudsOffsetWorldSpace = Vector3.new(0, FEEDBACK.MarkerLift + bob, 0)
				guideBeam.Enabled = true
				guideMarker.Enabled = true
			else
				guideBeam.Enabled = false
				guideMarker.Enabled = false
				if now >= guideUntil or nearOwnBlob then
					guideUntil = 0
				end
			end
		end

		local pending = pendingThrow
		if not pending then
			return
		end
		local cooldown = getArmCooldown()
		if not cooldown or now >= pending.expiresAt then
			pendingThrow = nil
		elseif now - lastThrow >= cooldown then
			throwAt(pending.point)
		end
	end)

	local function throwFromPointer(point: Vector2): boolean
		local guiPoint = point - GuiService:GetGuiInset()
		for _, object in playerGui:GetGuiObjectsAtPosition(guiPoint.X, guiPoint.Y) do
			if object:IsA("GuiButton") or object:FindFirstAncestorWhichIsA("GuiButton") then
				pendingThrow = nil
				return false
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
					return false
				end
			end
		end
		return throwAt(point)
	end

	-- A held Tool (the Snowball) owns clicks and taps through Tool.Activated, so they are not food throws.
	local function holdingTool(): boolean
		local character = player.Character
		return character ~= nil and character:FindFirstChildOfClass("Tool") ~= nil
	end

	-- Hold-to-feed: the press that threw keeps throwing at the arm cooldown until it lifts.
	local heldInput: InputObject? = nil
	local heldAtPointer = false
	local function holdFrom(input: InputObject, atPointer: boolean?)
		heldInput = input
		heldAtPointer = atPointer == true
	end
	local function stopHold()
		heldInput = nil
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if holdingTool() then
				return
			end
			if throwFromPointer(UserInputService:GetMouseLocation()) then
				holdFrom(input, true)
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			if holdingTool() then
				return -- R2 activates the held Tool instead
			end
			if throwAt(nil) then
				holdFrom(input)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == heldInput then
			stopHold()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(stopHold)
	GuiService.MenuOpened:Connect(stopHold)
	player.CharacterRemoving:Connect(stopHold)
	RunService.Heartbeat:Connect(function()
		if not heldInput or pendingThrow then
			return
		end
		local cooldown = getArmCooldown()
		if not cooldown or holdingTool() then
			stopHold()
			return
		end
		if
			not ThrowController.ShouldHoldThrow(
				true,
				GuiService.MenuIsOpen,
				os.clock() - lastThrow,
				cooldown
			)
		then
			return
		end
		-- Re-aim at the cursor each throw; moving onto a button or a drop ends the hold.
		local threw = if heldAtPointer
			then throwFromPointer(UserInputService:GetMouseLocation())
			else throwAt(nil)
		if not threw then
			stopHold()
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
		addTouchButton(playerGui, throwAt, holdFrom, function(button, attached)
			if attached then
				touchButton = button
			elseif touchButton == button then
				touchButton = nil
			end
		end)
	end
end

return table.freeze(ThrowController)
