--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local WeatherMath = require(ReplicatedStorage.Shared.WeatherMath)

local ClientSettings = require(script.Parent.ClientSettings)
local PopupQueue = require(script.Parent.PopupQueue)

local player = Players.LocalPlayer

local WeatherFx = {}
local colors: { [string]: Color3 } = {
	SprinkleShower = Color3.fromRGB(255, 182, 219),
	SugarBreeze = Color3.fromRGB(172, 243, 255),
	GoldenHour = Color3.fromRGB(255, 216, 126),
	JellyDrizzle = Color3.fromRGB(194, 167, 255),
}

local function makeBanner(stack: Frame, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 32)
	label.BackgroundColor3 = Color3.fromRGB(49, 33, 66)
	label.BackgroundTransparency = 0.12
	label.TextColor3 = Color3.fromRGB(255, 248, 230)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Active = false
	label.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(360, 32)
	limit.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = label
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	label.Parent = stack
	return label
end

function WeatherFx.Init(_playerGui: PlayerGui): () -> ()
	local stack = PopupQueue.TopBanners()
	local banner = makeBanner(stack, 20)
	local toast = makeBanner(stack, 21)

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "SkySnacksWeatherTint"
	tint.Enabled = false
	tint.Parent = Lighting

	local emitterPart: Part? = nil
	local activeId = ""
	local prefix = ""
	local suffix = ""
	local deadline = 0
	local lastSecond = -1
	local toastDeadline = 0
	local destroyed = false
	local connections: { RBXScriptConnection } = {}
	local emitterOffset = Vector3.new(0, 18, 0)

	local function setWeather(id: string)
		if id == activeId then
			return
		end
		activeId = id
		if emitterPart then
			emitterPart:Destroy()
			emitterPart = nil
		end
		local color = colors[id]
		tint.Enabled = color ~= nil
		tint.TintColor = if color
			then Color3.new(1, 1, 1):Lerp(color, 0.25)
			else Color3.new(1, 1, 1)
		if not color then
			return
		end

		local part = Instance.new("Part")
		part.Name = "SkySnacksWeatherEmitter"
		part.Size = Vector3.new(40, 1, 40)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(color)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.SpreadAngle = Vector2.new(45, 45)
		emitter.Speed = NumberRange.new(8, 13)
		emitter.Acceleration = Vector3.new(0, -8, 0)
		emitter.Rate = Config.Performance.WeatherParticleRate
		emitter.Lifetime = NumberRange.new(1, 1.6)
		emitter.Size = NumberSequence.new(0.35)
		emitter.Enabled = not ClientSettings.LowGraphics()
		emitter.Parent = part
		emitterPart = part
	end

	local function refreshLowGraphics()
		local part = emitterPart
		if not part then
			return
		end
		local emitter = part:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter.Enabled = not ClientSettings.LowGraphics()
		end
	end
	table.insert(
		connections,
		player:GetAttributeChangedSignal("LowGraphics"):Connect(refreshLowGraphics)
	)

	local function refresh()
		local id = workspace:GetAttribute("Weather")
		local warningId = workspace:GetAttribute("WeatherWarning")
		local active = if typeof(id) == "string" then WeatherMath.Get(id) else nil
		local warning = if typeof(warningId) == "string" then WeatherMath.Get(warningId) else nil
		local finish = workspace:GetAttribute(if active then "WeatherEndsAt" else "WeatherStartsAt")
		setWeather(if active then active.Id else "")
		deadline = if (active or warning) and typeof(finish) == "number" then finish else 0
		prefix = if active
			then string.upper(active.Name) .. "  "
			elseif warning then warning.Name .. " in "
			else ""
		suffix = if active then "" else "!"
		lastSecond = -1
	end

	for _, attribute in { "Weather", "WeatherEndsAt", "WeatherWarning", "WeatherStartsAt" } do
		table.insert(connections, workspace:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	refresh()

	local lastPopper = ReplicatedStorage:GetAttribute("PartyPopperId")
	table.insert(
		connections,
		ReplicatedStorage:GetAttributeChangedSignal("PartyPopperId"):Connect(function()
			local id = ReplicatedStorage:GetAttribute("PartyPopperId")
			if typeof(id) ~= "number" or id <= 0 or id == lastPopper then
				return
			end
			lastPopper = id
			task.defer(function()
				if destroyed or id ~= ReplicatedStorage:GetAttribute("PartyPopperId") then
					return
				end
				local name = ReplicatedStorage:GetAttribute("PartyPopperPlayer")
				if typeof(name) == "string" and name ~= "" then
					toast.Text = name .. " popped a Party Popper!"
					toastDeadline = workspace:GetServerTimeNow() + Config.WeatherPartyToastSeconds
					toast.Visible = true
				end
			end)
		end)
	)

	local followInterval = 1 / Config.Performance.SnowCameraFollowHz
	local followAccum = 0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt)
			local now = workspace:GetServerTimeNow()
			local seconds = math.max(0, math.ceil(deadline - now))
			if seconds ~= lastSecond then
				lastSecond = seconds
				banner.Visible = seconds > 0
				if seconds > 0 then
					banner.Text = string.format(
						"%s%d:%02d%s",
						prefix,
						math.floor(seconds / 60),
						seconds % 60,
						suffix
					)
				end
			end
			if toast.Visible and now >= toastDeadline then
				toast.Visible = false
			end
			followAccum += dt
			if followAccum < followInterval then
				return
			end
			followAccum %= followInterval -- keep the remainder so low FPS still hits the Hz
			local part = emitterPart
			local camera = workspace.CurrentCamera
			if part and camera then
				part.CFrame = CFrame.new(camera.CFrame.Position + emitterOffset)
				if not part.Parent then
					part.Parent = workspace
				end
			end
		end)
	)

	return function()
		destroyed = true
		for _, connection in connections do
			connection:Disconnect()
		end
		setWeather("")
		tint:Destroy()
		banner:Destroy()
		toast:Destroy()
	end
end

return table.freeze(WeatherFx)
