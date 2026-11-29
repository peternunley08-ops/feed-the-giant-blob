--!strict
-- Renders POP Mutation looks on every blob and shows personal + Starry celebration banners.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local MutationMath = require(ReplicatedStorage.Shared.MutationMath)
local PopupQueue = require(script.Parent.PopupQueue)
local Startup = require(script.Parent.Startup)

type BlobState = {
	blob: Model,
	body: BasePart,
	baseColor: Color3,
	appliedColor: Color3?,
	applying: boolean,
}

local FX_TAG_ATTR = "MutationFx"
local PERSONAL_DURATION = 3.5
local STARRY_DURATION = 5.0
local FROSTY_TINT = Color3.fromRGB(165, 232, 255)
local STARRY_COLOR = Color3.fromRGB(48, 30, 128)

local BANNER_COLORS: { [string]: Color3 } = {
	Sparkly = Color3.fromRGB(245, 184, 36),
	Jelly = Color3.fromRGB(78, 205, 196),
	Frosty = Color3.fromRGB(92, 188, 255),
	Bubbly = Color3.fromRGB(238, 122, 206),
	Starry = Color3.fromRGB(86, 52, 196),
}

local player = Players.LocalPlayer
local MutationFx = {}
local started = false

local function formatMultiplier(value: number): string
	if value % 1 == 0 then
		return string.format("%dx", value)
	end
	return string.format("%.1fx", value)
end

local function formatOdds(odds: number): string
	if odds % 1 == 0 then
		return string.format("%d%%", odds)
	end
	return string.format("%g%%", odds)
end

local function tagFx(instance: Instance, name: string, parent: Instance)
	instance.Name = "MutationFx_" .. name
	instance:SetAttribute(FX_TAG_ATTR, true)
	instance.Parent = parent
end

local function clearMutationFx(body: BasePart)
	for _, child in body:GetChildren() do
		if child:GetAttribute(FX_TAG_ATTR) == true then
			child:Destroy()
		end
	end
end

local function addLight(
	body: BasePart,
	name: string,
	color: Color3,
	brightness: number,
	range: number
)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	tagFx(light, name, body)
end

local function addSparkles(body: BasePart, name: string, color: Color3)
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = color
	tagFx(sparkles, name, body)
end

local function applyMutationVisual(state: BlobState, mutationId: string)
	local body = state.body
	-- Capture any server-driven color change (e.g. tier-up) before computing mutation color.
	if state.appliedColor == nil or body.Color ~= state.appliedColor then
		state.baseColor = body.Color
	end

	clearMutationFx(body)
	body.Material = Enum.Material.SmoothPlastic
	body.Transparency = 0
	body.Reflectance = 0

	local targetColor = state.baseColor
	if mutationId == "Sparkly" then
		addSparkles(body, "SparklySparkles", Color3.fromRGB(255, 240, 140))
		addLight(body, "SparklyLight", Color3.fromRGB(255, 238, 150), 1.2, 14)
		local glitter = Instance.new("ParticleEmitter")
		glitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 226, 94)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 210)),
		})
		glitter.LightEmission = 1
		glitter.Rate = 18
		glitter.Lifetime = NumberRange.new(0.6, 1.2)
		glitter.Speed = NumberRange.new(1.5, 4.5)
		glitter.SpreadAngle = Vector2.new(180, 180)
		glitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 0),
		})
		tagFx(glitter, "SparklyGlitter", body)
	elseif mutationId == "Jelly" then
		body.Material = Enum.Material.Glass
		body.Transparency = 0.35
		body.Reflectance = 0.2
		local sheen = Instance.new("ParticleEmitter")
		sheen.Color = ColorSequence.new(Color3.fromRGB(235, 255, 255))
		sheen.LightEmission = 0.5
		sheen.Rate = 6
		sheen.Lifetime = NumberRange.new(0.8, 1.4)
		sheen.Speed = NumberRange.new(0.5, 1.5)
		sheen.SpreadAngle = Vector2.new(180, 180)
		sheen.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 0),
		})
		sheen.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		tagFx(sheen, "JellySheen", body)
	elseif mutationId == "Frosty" then
		body.Material = Enum.Material.Ice
		targetColor = state.baseColor:Lerp(FROSTY_TINT, 0.55)
		addLight(body, "FrostyLight", Color3.fromRGB(150, 225, 255), 1.4, 16)
		local snow = Instance.new("ParticleEmitter")
		snow.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 232, 255)),
		})
		snow.EmissionDirection = Enum.NormalId.Top
		snow.Acceleration = Vector3.new(0, -4, 0)
		snow.LightEmission = 0.4
		snow.Rate = 16
		snow.Lifetime = NumberRange.new(1.2, 2.2)
		snow.Speed = NumberRange.new(0.5, 2)
		snow.SpreadAngle = Vector2.new(75, 75)
		snow.RotSpeed = NumberRange.new(-90, 90)
		snow.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.8, 0.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		tagFx(snow, "FrostySnow", body)
	elseif mutationId == "Bubbly" then
		body.Reflectance = 0.1
		local bubbles = Instance.new("ParticleEmitter")
		bubbles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 240, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 175, 235)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 245, 185)),
		})
		bubbles.EmissionDirection = Enum.NormalId.Top
		bubbles.Acceleration = Vector3.new(0, 3.5, 0)
		bubbles.Drag = 1.5
		bubbles.LightEmission = 0.6
		bubbles.Rate = 14
		bubbles.Lifetime = NumberRange.new(1.2, 2.2)
		bubbles.Speed = NumberRange.new(2, 4.5)
		bubbles.SpreadAngle = Vector2.new(60, 60)
		bubbles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.8, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		})
		bubbles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.85, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		tagFx(bubbles, "BubblyBubbles", body)
	elseif mutationId == "Starry" then
		body.Material = Enum.Material.Neon
		targetColor = STARRY_COLOR
		addLight(body, "StarryLight", Color3.fromRGB(190, 155, 255), 2.2, 22)
		addSparkles(body, "StarrySparkles", Color3.fromRGB(255, 230, 120))
		local stars = Instance.new("ParticleEmitter")
		stars.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 225, 255)),
		})
		stars.LightEmission = 1
		stars.Rate = 28
		stars.Lifetime = NumberRange.new(0.7, 1.5)
		stars.Speed = NumberRange.new(1.5, 5)
		stars.SpreadAngle = Vector2.new(180, 180)
		stars.RotSpeed = NumberRange.new(-120, 120)
		stars.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.35, 0.75),
			NumberSequenceKeypoint.new(1, 0),
		})
		tagFx(stars, "StarryStars", body)
	end

	if body.Color ~= targetColor then
		state.applying = true
		body.Color = targetColor
		state.appliedColor = body.Color
		state.applying = false
	else
		state.appliedColor = body.Color
	end
end

local function createBanner(
	parent: Instance,
	name: string,
	order: number,
	maxTextSize: number
): (TextLabel, UIStroke)
	local banner = Instance.new("TextLabel")
	banner.Name = name
	banner.LayoutOrder = order
	banner.Size = UDim2.new(1, 0, 0, 44)
	banner.BackgroundColor3 = Color3.fromRGB(56, 44, 87)
	banner.BorderSizePixel = 0
	banner.TextColor3 = Color3.new(1, 1, 1)
	banner.TextStrokeColor3 = Color3.fromRGB(28, 18, 46)
	banner.TextStrokeTransparency = 0.2
	banner.Font = Enum.Font.FredokaOne
	banner.TextScaled = true
	banner.TextWrapped = true
	banner.Visible = false
	banner.Active = false
	banner.Selectable = false
	banner.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = banner

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(28, 18, 46)
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = banner

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = banner

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = maxTextSize
	textLimit.Parent = banner

	return banner, stroke
end

local function makeBannerController(banner: TextLabel, stroke: UIStroke, duration: number)
	local token = 0
	local bannerTween: Tween? = nil
	local strokeTween: Tween? = nil
	return function(text: string, color: Color3)
		token += 1
		local myToken = token
		if bannerTween then
			bannerTween:Cancel()
			bannerTween = nil
		end
		if strokeTween then
			strokeTween:Cancel()
			strokeTween = nil
		end
		banner.Text = text
		banner.BackgroundColor3 = color
		banner.BackgroundTransparency = 0.05
		banner.TextTransparency = 0
		banner.TextStrokeTransparency = 0.2
		stroke.Transparency = 0
		banner.Visible = true
		task.delay(duration, function()
			if token ~= myToken or not banner.Parent then
				return
			end
			local info = TweenInfo.new(0.35)
			local fadeBanner = TweenService:Create(banner, info, {
				BackgroundTransparency = 1,
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			})
			local fadeStroke = TweenService:Create(stroke, info, {
				Transparency = 1,
			})
			bannerTween = fadeBanner
			strokeTween = fadeStroke
			fadeBanner.Completed:Connect(function()
				if token == myToken then
					banner.Visible = false
				end
			end)
			fadeBanner:Play()
			fadeStroke:Play()
		end)
	end
end

local function watchBlobs()
	local watchedBlobs: { [Model]: { RBXScriptConnection } } = {}
	local watchedPlots: { [Model]: { RBXScriptConnection } } = {}

	local function disconnectAll(list: { RBXScriptConnection })
		for _, connection in list do
			connection:Disconnect()
		end
	end

	local function watchBlob(blob: Model)
		if watchedBlobs[blob] then
			return
		end
		local connections: { RBXScriptConnection } = {}
		watchedBlobs[blob] = connections

		local function readMutation(): string
			local attr = blob:GetAttribute("Mutation")
			return if typeof(attr) == "string" then attr else "None"
		end

		local bodyAttached = false
		local function attachBody(body: BasePart)
			if bodyAttached then
				return
			end
			bodyAttached = true
			local state: BlobState = {
				blob = blob,
				body = body,
				baseColor = body.Color,
				appliedColor = nil,
				applying = false,
			}
			applyMutationVisual(state, readMutation())
			table.insert(
				connections,
				blob:GetAttributeChangedSignal("Mutation"):Connect(function()
					applyMutationVisual(state, readMutation())
				end)
			)
			table.insert(
				connections,
				body:GetPropertyChangedSignal("Color"):Connect(function()
					if
						state.applying
						or (state.appliedColor ~= nil and body.Color == state.appliedColor)
					then
						return
					end
					state.baseColor = body.Color
					state.appliedColor = body.Color
					applyMutationVisual(state, readMutation())
				end)
			)
		end

		local existingBody = blob:FindFirstChild("Body")
		if existingBody and existingBody:IsA("BasePart") then
			attachBody(existingBody)
		else
			table.insert(
				connections,
				blob.ChildAdded:Connect(function(child: Instance)
					if child.Name == "Body" and child:IsA("BasePart") then
						attachBody(child)
					end
				end)
			)
		end

		table.insert(
			connections,
			blob.Destroying:Connect(function()
				local list = watchedBlobs[blob]
				if list then
					watchedBlobs[blob] = nil
					disconnectAll(list)
				end
			end)
		)
	end

	local function watchPlot(plot: Instance)
		if not plot:IsA("Model") or watchedPlots[plot] then
			return
		end
		local connections: { RBXScriptConnection } = {}
		watchedPlots[plot] = connections

		local existingBlob = plot:FindFirstChild("Blob")
		if existingBlob and existingBlob:IsA("Model") then
			watchBlob(existingBlob)
		end
		table.insert(
			connections,
			plot.ChildAdded:Connect(function(child: Instance)
				if child.Name == "Blob" and child:IsA("Model") then
					watchBlob(child)
				end
			end)
		)
		table.insert(
			connections,
			plot.Destroying:Connect(function()
				local list = watchedPlots[plot]
				if list then
					watchedPlots[plot] = nil
					disconnectAll(list)
				end
			end)
		)
	end

	for _, plot in CollectionService:GetTagged("Plot") do
		watchPlot(plot)
	end
	CollectionService:GetInstanceAddedSignal("Plot"):Connect(watchPlot)
end

local function watchBanners()
	local playerGui = Startup.Wait(player, "PlayerGui", "MutationFx")
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "MutationBanners"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	gui.IgnoreGuiInset = false
	gui.Parent = playerGui

	local stack = Instance.new("Frame")
	stack.Name = "BannerStack"
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.Position = UDim2.new(0.5, 0, 0, 86)
	stack.Size = UDim2.new(0.9, 0, 0, 108)
	stack.BackgroundTransparency = 1
	stack.Active = false
	stack.Parent = gui
	-- The banners share the top-center spot with the Store, Upgrades and Blob-dex panels,
	-- so they hide while one of them is open.
	stack.Visible = not PopupQueue.IsTopPanelOpen()
	PopupQueue.OnTopPanelChanged(function(open)
		stack.Visible = not open
	end)

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(420, 108)
	sizeLimit.Parent = stack

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = stack

	local personalBanner, personalStroke = createBanner(stack, "PersonalMutationBanner", 1, 22)
	local showPersonal = makeBannerController(personalBanner, personalStroke, PERSONAL_DURATION)
	local starryBanner, starryStroke = createBanner(stack, "StarryServerBanner", 2, 20)
	local showStarry = makeBannerController(starryBanner, starryStroke, STARRY_DURATION)

	local lastPops = player:GetAttribute("Pops")
	player:GetAttributeChangedSignal("Pops"):Connect(function()
		local pops = player:GetAttribute("Pops")
		local increased = typeof(lastPops) == "number"
			and typeof(pops) == "number"
			and pops > lastPops
		lastPops = pops
		if not increased then
			return
		end
		local mutation = player:GetAttribute("Mutation")
		if typeof(mutation) ~= "string" or mutation == "None" then
			return
		end
		local def = MutationMath.Get(mutation)
		local text = string.format(
			"%s BLOB! (%s POP)",
			string.upper(def.Id),
			formatMultiplier(def.PayoutMultiplier)
		)
		local color = BANNER_COLORS[def.Id] or Color3.fromRGB(56, 44, 87)
		showPersonal(text, color)
	end)

	local function readStarryId(): number
		local value = ReplicatedStorage:GetAttribute("StarryAnnouncementId")
		return if typeof(value) == "number" then value else 0
	end

	local lastStarryId = readStarryId()
	ReplicatedStorage:GetAttributeChangedSignal("StarryAnnouncementId"):Connect(function()
		local currentId = readStarryId()
		if currentId <= lastStarryId or currentId <= 0 then
			return
		end
		lastStarryId = currentId
		task.defer(function()
			if readStarryId() ~= currentId then
				return
			end
			local nameAttr = ReplicatedStorage:GetAttribute("StarryAnnouncementPlayer")
			local winner = if typeof(nameAttr) == "string" and nameAttr ~= ""
				then nameAttr
				else "Someone"
			local oddsText = formatOdds(MutationMath.Get("Starry").Odds)
			showStarry(
				string.format("%s's blob is STARRY! (%s)", winner, oddsText),
				BANNER_COLORS.Starry
			)
		end)
	end)
end

function MutationFx.Init()
	if started then
		return
	end
	started = true
	watchBlobs()
	task.spawn(watchBanners)
end

return table.freeze(MutationFx)
