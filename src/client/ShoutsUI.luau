--!strict
-- Preset Blob Shouts, client side. A "Shouts" button opens a 2x3 grid of the presets.
-- Picking one sends only its number; bubbles appear over a blob when the server stamps
-- a new ShoutId on that blob's owner. There is no text box anywhere.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PopupQueue = require(script.Parent.PopupQueue)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

local ShoutsUI = {}

local player = Players.LocalPlayer
local FADE_SECONDS = 0.4
local BUTTON_W, BUTTON_H, GAP = 92, 36, 4

local grid: Frame
local bubbles: { [Player]: BillboardGui } = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function styleButton(button: TextButton, color: Color3)
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextStrokeTransparency = 0.6
	button.BackgroundColor3 = color
	button.AutoButtonColor = true
	corner(button, 10)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 18
	limit.Parent = button
end

-- The blob's Body, or the character's head if the player has no blob yet.
local function shoutTarget(owner: Player): BasePart?
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		if blob and blob:GetAttribute("OwnerUserId") == owner.UserId then
			local body = blob:FindFirstChild("Body")
			if body and body:IsA("BasePart") then
				return body
			end
		end
	end
	local head = owner.Character and owner.Character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head else nil
end

local function showBubble(owner: Player, index: number)
	local text = Config.Shouts.Messages[index]
	local target = shoutTarget(owner)
	if not text or not target then
		return
	end
	local old = bubbles[owner]
	if old then
		old:Destroy()
	end

	local bubble = Instance.new("BillboardGui")
	bubble.Name = "Shout_" .. owner.Name
	bubble.ResetOnSpawn = false
	bubble.AlwaysOnTop = true
	bubble.LightInfluence = 0
	bubble.Size = UDim2.fromOffset(170, 50)
	bubble.StudsOffsetWorldSpace = Vector3.new(0, target.Size.Y / 2 + 3, 0)
	bubble.MaxDistance = 250
	bubble.Adornee = target

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.new(1, 1, 1)
	label.TextColor3 = Color3.fromRGB(70, 40, 110)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.Parent = bubble
	corner(label, 18)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 40, 110)
	stroke.Thickness = 2
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = label

	bubble.Parent = player:WaitForChild("PlayerGui")
	bubbles[owner] = bubble

	task.delay(Config.Shouts.ShowSeconds - FADE_SECONDS, function()
		if bubbles[owner] ~= bubble then
			return
		end
		local info = TweenInfo.new(FADE_SECONDS)
		TweenService:Create(label, info, { BackgroundTransparency = 1, TextTransparency = 1 })
			:Play()
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		task.wait(FADE_SECONDS)
		if bubbles[owner] == bubble then
			bubbles[owner] = nil
		end
		bubble:Destroy()
	end)
end

local function watch(owner: Player)
	-- Shouts made before we joined are skipped: only ids above the first seen one count.
	local lastId = owner:GetAttribute("ShoutId")
	owner:GetAttributeChangedSignal("ShoutId"):Connect(function()
		local id = owner:GetAttribute("ShoutId")
		local index = owner:GetAttribute("ShoutIndex")
		if typeof(id) == "number" and id ~= lastId and typeof(index) == "number" then
			lastId = id
			showBubble(owner, index)
		end
	end)
end

local function build(): ScreenGui
	local remote =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.Shout) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "Shouts"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Mid-left: below the top HUD (Y = 6..120) and the desktop chat box, above the phone
	-- thumbstick. The grid opens to the right of the button, centred on the same line.
	local toggle = Instance.new("TextButton")
	toggle.Name = "ShoutsToggle"
	toggle.Text = "Shouts"
	toggle.AnchorPoint = Vector2.new(0, 0.5)
	toggle.Position = UDim2.new(0, 8, 0.5, 0)
	toggle.Size = UDim2.fromOffset(84, 34)
	styleButton(toggle, Color3.fromRGB(255, 140, 60))
	toggle.Parent = gui

	grid = Instance.new("Frame")
	grid.Name = "ShoutsGrid"
	grid.BackgroundTransparency = 1
	grid.AnchorPoint = Vector2.new(0, 0.5)
	grid.Position = UDim2.new(0, 98, 0.5, 0)
	grid.Size = UDim2.fromOffset(BUTTON_W * 2 + GAP, BUTTON_H * 3 + GAP * 2)
	grid.Visible = false
	grid.Parent = gui
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(BUTTON_W, BUTTON_H)
	layout.CellPadding = UDim2.fromOffset(GAP, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	for index, text in Config.Shouts.Messages do
		local button = Instance.new("TextButton")
		button.Name = "Shout" .. index
		button.LayoutOrder = index
		button.Text = text
		styleButton(button, Color3.fromRGB(70, 40, 110))
		button.Parent = grid
		button.Activated:Connect(function()
			remote:FireServer(index)
			grid.Visible = false
		end)
	end

	toggle.Activated:Connect(function()
		grid.Visible = not grid.Visible
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB and grid.Visible then
			grid.Visible = false
		end
	end)
	return gui
end

local function watchServerShouts(gui: ScreenGui)
	local banner = Instance.new("TextLabel")
	banner.Name = "ServerShout"
	banner.LayoutOrder = 33
	banner.Size = UDim2.new(1, 0, 0, 36)
	banner.BackgroundColor3 = Color3.fromRGB(70, 40, 110)
	banner.TextColor3 = Color3.new(1, 1, 1)
	banner.Font = Enum.Font.GothamBold
	banner.TextScaled = true
	banner.Visible = false
	banner.Active = false
	corner(banner, 8)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(380, 40)
	limit.Parent = banner
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = banner
	banner.Parent = PopupQueue.TopBanners()

	local toastId = 0
	local function show(message: string)
		toastId += 1
		local id = toastId
		banner.Text = message
		banner.Visible = true
		task.delay(Config.Shouts.ServerAnnounceShowSeconds, function()
			if gui.Parent and id == toastId then
				banner.Visible = false
			end
		end)
	end

	local lastId = ReplicatedStorage:GetAttribute("ServerShoutId")
	if typeof(lastId) ~= "number" then
		lastId = 0
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerShoutId"):Connect(function()
		local id = ReplicatedStorage:GetAttribute("ServerShoutId")
		if typeof(id) ~= "number" or id <= lastId then
			return
		end
		lastId = id
		task.defer(function()
			if id ~= ReplicatedStorage:GetAttribute("ServerShoutId") then
				return
			end
			local text = ReplicatedStorage:GetAttribute("ServerShoutText")
			if typeof(text) == "string" and text ~= "" then
				show(text)
			end
		end)
	end)
end

function ShoutsUI.Init()
	local gui = build()
	watchServerShouts(gui)
	for _, other in Players:GetPlayers() do
		watch(other)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(other)
		local bubble = bubbles[other]
		bubbles[other] = nil
		if bubble then
			bubble:Destroy()
		end
	end)
end

return table.freeze(ShoutsUI)
