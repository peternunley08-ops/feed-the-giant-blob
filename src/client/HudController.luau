--!strict

local Startup = require(script.Parent.Startup)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local HudController = {}

function HudController.FindBlob(owner: Player): BasePart?
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		if blob and blob:GetAttribute("OwnerUserId") == owner.UserId then
			local body = blob:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				return body
			end
		end
	end
	return nil
end

function HudController.Label(parent: Instance, text: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = parent
	return label
end

function HudController.Init()
	local playerGui = Startup.Wait(player, "PlayerGui", "HudController")
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BlobHUD"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 6)
	bar.Size = UDim2.new(0.92, 0, 0, 36)
	bar.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
	bar.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(400, 36)
	limit.Parent = bar

	local coins = HudController.Label(bar, "Coins  ...")
	coins.Size = UDim2.fromScale(0.37, 0.62)
	coins.Position = UDim2.fromScale(0.02, 0.19)

	local meter = Instance.new("Frame")
	meter.Position = UDim2.fromScale(0.41, 0.12)
	meter.Size = UDim2.fromScale(0.57, 0.76)
	meter.BackgroundColor3 = Color3.fromRGB(56, 44, 87)
	meter.Parent = bar
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(95, 42, 165)
	fill.BorderSizePixel = 0
	fill.Parent = meter
	local caption = HudController.Label(meter, "")
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Position = UDim2.fromScale(0.5, 0.5)
	caption.Size = UDim2.fromScale(0.85, 0.64)
	local pulseScale = Instance.new("UIScale")
	pulseScale.Parent = caption
	local pulse = TweenService:Create(
		pulseScale,
		TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.14 }
	)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(86, 23)
	billboard.MaxDistance = 0
	billboard.Parent = gui
	local worldText = HudController.Label(billboard, "")
	worldText.BackgroundColor3 = bar.BackgroundColor3
	worldText.BackgroundTransparency = 0.1

	task.spawn(function()
		local cash = Startup.Wait(
			Startup.Wait(player, "leaderstats", "HudController"),
			"Cash",
			"HudController"
		)
		if not cash or not cash:IsA("IntValue") then
			return
		end
		local function updateCoins()
			coins.Text = "Coins  " .. tostring(cash.Value)
		end
		cash.Changed:Connect(updateCoins)
		updateCoins()
	end)

	local wasReady = false
	task.spawn(function()
		while gui.Parent do
			local body = HudController.FindBlob(player)
			local blob = body and body.Parent
			local ready = blob ~= nil and blob:GetAttribute("ReadyToPop") == true
			local mass = player:GetAttribute("Mass") :: number? or 0
			local target = player:GetAttribute("PopMass") :: number? or 1
			local progress = math.clamp(mass / math.max(target, 1), 0, 1)
			local percent = tostring(math.floor(progress * 100)) .. "%"
			caption.Text = if ready then "READY TO POP!" else "POP  " .. percent
			fill.Size = UDim2.fromScale(progress, 1)
			billboard.Adornee = body
			if body then
				billboard.StudsOffsetWorldSpace = Vector3.yAxis * (body.Size.Y / 2 + 2)
			end
			worldText.Text = if ready then "POP!" else percent
			if ready ~= wasReady then
				wasReady = ready
				if ready then
					pulse:Play()
				else
					pulse:Cancel()
					pulseScale.Scale = 1
				end
			end
			task.wait(0.1)
		end
	end)
end

return table.freeze(HudController)
