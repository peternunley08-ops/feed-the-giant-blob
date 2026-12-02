--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)
local player = Players.LocalPlayer
local BigBangUI = {}

local ink = Color3.fromRGB(31, 22, 58)
local purple = Color3.fromRGB(94, 52, 168)
local gold = Color3.fromRGB(255, 216, 103)
local white = Color3.new(1, 1, 1)
-- Photosensitivity: the flash never starts fully opaque white.
local FLASH_START_TRANSPARENCY = 0.3

local function button(
	parent: Instance,
	title: string,
	x: number,
	y: number,
	w: number,
	h: number
): TextButton
	local control = Instance.new("TextButton")
	control.Position = UDim2.fromOffset(x, y)
	control.Size = UDim2.fromOffset(w, h)
	control.BackgroundColor3 = purple
	control.TextColor3 = white
	control.Text = title
	control.Font = Enum.Font.GothamBold
	control.TextSize = 15
	local corner = Instance.new("UICorner")
	corner.Parent = control
	control.Parent = parent
	return control
end

local function label(
	parent: Instance,
	title: string,
	y: number,
	height: number,
	size: number
): TextLabel
	local text = Instance.new("TextLabel")
	text.Position = UDim2.fromOffset(12, y)
	text.Size = UDim2.new(1, -24, 0, height)
	text.BackgroundTransparency = 1
	text.TextColor3 = white
	text.Font = Enum.Font.GothamBold
	text.TextSize = size
	text.TextWrapped = true
	text.Text = title
	text.Parent = parent
	return text
end

local function count(attribute: string): number
	return player:GetAttribute(attribute) :: number? or 0
end

local function createHud()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local rebirth = remotes:WaitForChild(RemoteNames.BigBang) :: RemoteEvent
	local selectShape = remotes:WaitForChild(RemoteNames.SelectShape) :: RemoteEvent
	local gui = Instance.new("ScreenGui")
	gui.Name = "BigBangHUD"
	gui.DisplayOrder = 12
	gui.ResetOnSpawn = false

	local bang = Instance.new("TextButton")
	bang.Name = "BigBangToggle"
	bang.Text = "Big Bang"
	bang.Visible = false
	local shapes = Instance.new("TextButton")
	shapes.Name = "ShapesToggle"
	shapes.Text = "Shapes"
	shapes.Visible = false

	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = ink
	shade.BackgroundTransparency = 0.3
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Visible = false
	shade.Parent = gui

	local playerGui = player:WaitForChild("PlayerGui")
	local hud = Startup.Wait(playerGui, "BlobHUD", "BigBangUI")
	if hud and hud:IsA("ScreenGui") then
		UiStyle.DockMenu(hud, bang, "BigBang", "gold")
		UiStyle.DockMenu(hud, shapes, "Shapes", "purple")
		UiStyle.RegisterPanel(hud, shade)
	else
		bang.Parent = gui
		shapes.Parent = gui
	end

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(320, 348)
	panel.BackgroundColor3 = ink
	panel.Parent = shade
	local panelCorner = Instance.new("UICorner")
	panelCorner.Parent = panel

	local confirmFrame = Instance.new("Frame")
	confirmFrame.Size = UDim2.fromScale(1, 1)
	confirmFrame.BackgroundTransparency = 1
	confirmFrame.Parent = panel
	label(confirmFrame, "BIG BANG", 8, 32, 23)
	label(confirmFrame, "What You Keep", 46, 22, 16).TextColor3 = gold
	label(confirmFrame, "Pops, Blob-dex, Babies, Eggs, Cosmetics,\nMuscle and Streak", 68, 43, 14)
	label(confirmFrame, "What Resets", 116, 22, 16).TextColor3 = gold
	label(
		confirmFrame,
		"Cash, Food â†’ Apple, Arm â†’ 1,\nBlob â†’ Green Tier 1",
		138,
		43,
		14
	)
	label(confirmFrame, "What You Gain", 186, 22, 16).TextColor3 = gold
	local gain = label(confirmFrame, "", 208, 75, 14)
	local cancel = button(confirmFrame, "Cancel", 12, 294, 115, 42)
	local confirm = button(confirmFrame, "Confirm BIG BANG", 135, 294, 173, 42)
	confirm.BackgroundColor3 = gold
	confirm.TextColor3 = ink

	local picker = Instance.new("Frame")
	picker.Size = UDim2.fromScale(1, 1)
	picker.BackgroundTransparency = 1
	picker.Visible = false
	picker.Parent = panel
	label(picker, "Blob Shapes", 12, 32, 23)
	local rows: { [string]: TextButton } = {}
	for index, shape in Config.BigBangShapes do
		local x = 12 + (index - 1) % 2 * 152
		local y = 58 + math.floor((index - 1) / 2) * 72
		local row = button(picker, shape, x, y, 144, 60)
		row.Activated:Connect(function()
			selectShape:FireServer(shape)
		end)
		rows[shape] = row
	end
	local done = button(picker, "Done", 12, 294, 296, 42)

	local function close()
		shade.Visible = false
	end
	local function open(isPicker: boolean)
		confirmFrame.Visible = not isPicker
		picker.Visible = isPicker
		shade.Visible = true
	end
	cancel.Activated:Connect(close)
	done.Activated:Connect(close)
	bang.Activated:Connect(function()
		local nextBang = count("BigBangs") + 1
		gain.Text =
			string.format("+1 Stardust = +%g%% coins forever", Config.BigBangCoinBonus * 100)
		if nextBang < #Config.BigBangShapes then
			gain.Text ..= "\nNext shape: " .. BlobMath.ShapeForBigBang(nextBang)
		end
		open(false)
	end)
	shapes.Activated:Connect(function()
		open(true)
	end)
	confirm.Activated:Connect(function()
		close()
		rebirth:FireServer()
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB and shade.Visible then
			close()
		end
	end)

	local function refresh()
		bang.Visible = count("RainbowPops") >= 1
		shapes.Visible = count("BigBangs") >= 1
		if shade.Visible and confirmFrame.Visible and not bang.Visible then
			close()
		end
		local owned: { [string]: boolean } = { Round = true }
		local encoded = player:GetAttribute("ShapesJson")
		if typeof(encoded) == "string" then
			local ok, result = pcall(HttpService.JSONDecode, HttpService, encoded)
			if ok and typeof(result) == "table" then
				owned = result
			end
		end
		local equipped = player:GetAttribute("Shape")
		for shape, row in rows do
			local unlocked = owned[shape] == true
			local active = equipped == shape
			row.Interactable = unlocked
			row.Selectable = unlocked
			row.BackgroundColor3 = if active
				then gold
				elseif unlocked then purple
				else Color3.fromRGB(62, 55, 76)
			row.TextColor3 = if active then ink else white
			row.Text = shape
				.. (if active then "\nEquipped" elseif unlocked then "\nUnlocked" else "\nLocked")
		end
	end
	for _, attribute in { "BigBangs", "RainbowPops", "Shape", "ShapesJson" } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	refresh()

	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = white
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 1
	flash.ZIndex = 5
	flash.Parent = gui
	local banner = label(gui, "", 278, 60, 21)
	banner.BackgroundColor3 = purple
	banner.BackgroundTransparency = 0
	banner.ZIndex = 6
	banner.Visible = false

	local lastId = count("BigBangEventId")
	local flashTween: Tween? = nil
	player:GetAttributeChangedSignal("BigBangEventId"):Connect(function()
		local id = count("BigBangEventId")
		task.defer(function()
			if id <= lastId or count("BigBangEventId") ~= id then
				return
			end
			lastId = id
			close()
			if flashTween then
				flashTween:Cancel()
				flashTween = nil
			end
			flash.BackgroundTransparency = 1
			if not PopImpact.ReducedMotion() then
				flash.BackgroundTransparency = FLASH_START_TRANSPARENCY
				local tween =
					TweenService:Create(flash, TweenInfo.new(Config.BigBangFlashSeconds), {
						BackgroundTransparency = 1,
					})
				flashTween = tween
				tween:Play()
			end
			local shape = player:GetAttribute("LastBigBangShape")
			banner.Text = "BIG BANG!  +1 Stardust\n"
				.. (if typeof(shape) == "string" then shape .. " equipped" else "New run started")
			banner.Visible = true
			task.delay(Config.BigBangBannerSeconds, function()
				if lastId == id then
					banner.Visible = false
				end
			end)
		end)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

type Piece = { offset: Vector3, size: Vector3, angle: number?, block: boolean? }
local silhouettes: { [string]: { Piece } } = {
	Cube = { { offset = Vector3.zero, size = Vector3.new(0.86, 0.86, 0.67), block = true } },
	Heart = {
		{
			offset = Vector3.new(0, -0.13, 0),
			size = Vector3.new(0.53, 0.53, 0.63),
			angle = 45,
			block = true,
		},
		{ offset = Vector3.new(-0.23, 0.17, 0), size = Vector3.new(0.56, 0.62, 0.66) },
		{ offset = Vector3.new(0.23, 0.17, 0), size = Vector3.new(0.56, 0.62, 0.66) },
	},
	Cloud = {
		{ offset = Vector3.new(-0.33, -0.05, 0), size = Vector3.new(0.57, 0.56, 0.61) },
		{ offset = Vector3.new(0, 0.1, 0), size = Vector3.new(0.76, 0.78, 0.67) },
		{ offset = Vector3.new(0.33, -0.05, 0), size = Vector3.new(0.57, 0.56, 0.61) },
	},
	Bean = {
		{
			offset = Vector3.new(-0.15, -0.11, 0),
			size = Vector3.new(0.74, 0.67, 0.66),
			angle = -24,
		},
		{ offset = Vector3.new(0.15, 0.12, 0), size = Vector3.new(0.68, 0.66, 0.64), angle = -24 },
	},
	Star = { { offset = Vector3.zero, size = Vector3.new(0.73, 0.73, 0.66) } },
}
for index = 0, 4 do
	local angle = index * 72
	local radians = math.rad(angle)
	table.insert(silhouettes.Star, {
		offset = Vector3.new(-math.sin(radians), math.cos(radians), 0) * 0.35,
		size = Vector3.new(0.32, 0.65, 0.46),
		angle = angle,
	})
end

local function watchBlobs()
	local map = workspace:WaitForChild("Map")
	local watched: { [Model]: () -> () } = {}

	local function watch(instance: Instance)
		if not instance:IsA("Model") or instance.Name ~= "Blob" or watched[instance] then
			return
		end
		local blob = instance
		local connections: { RBXScriptConnection } = {}
		local bodyConnections: { RBXScriptConnection } = {}
		local body: BasePart? = nil
		local belly: BasePart? = nil
		local visual: Folder? = nil
		local lastShape: string? = nil
		local parts: { Part } = {}

		local function clear()
			if visual then
				visual:Destroy()
				visual = nil
			end
			if body then
				body.LocalTransparencyModifier = 0
			end
			if belly then
				belly.LocalTransparencyModifier = 0
			end
			lastShape = nil
			table.clear(parts)
		end

		local function update()
			local anchor = body
			local shape = blob:GetAttribute("Shape")
			local pieces = if typeof(shape) == "string" then silhouettes[shape] else nil
			if not anchor or not pieces or not blob:IsDescendantOf(map) then
				clear()
				return
			end
			if shape ~= lastShape or not visual then
				clear()
				local folder = Instance.new("Folder")
				folder.Name = "BlobShapeVisual"
				for index, piece in pieces do
					local part = Instance.new("Part")
					part.Anchored = true
					part.CanCollide = false
					part.CanTouch = false
					part.CanQuery = false
					part.Shape = if piece.block then Enum.PartType.Block else Enum.PartType.Ball
					part.Parent = folder
					parts[index] = part
				end
				visual = folder
				lastShape = shape :: string
			end

			local folder = visual :: Folder
			for index, piece in pieces do
				local part = parts[index]
				part.Size = piece.size * anchor.Size
				part.CFrame = anchor.CFrame
					* CFrame.new(piece.offset * anchor.Size)
					* CFrame.Angles(0, 0, math.rad(piece.angle or 0))
				part.Color = anchor.Color
				part.Material = anchor.Material
			end
			folder.Parent = workspace
			anchor.LocalTransparencyModifier = 1
			if belly then
				belly.LocalTransparencyModifier = 1
			end
		end

		local function bindParts()
			local foundBody = blob:FindFirstChild("Body")
			local nextBody = if foundBody and foundBody:IsA("BasePart") then foundBody else nil
			local foundBelly = blob:FindFirstChild("Belly")
			local nextBelly = if foundBelly and foundBelly:IsA("BasePart") then foundBelly else nil
			if body ~= nextBody or belly ~= nextBelly then
				clear()
				belly = nextBelly
			end
			if body ~= nextBody then
				for _, connection in bodyConnections do
					connection:Disconnect()
				end
				table.clear(bodyConnections)
				body = nextBody
				if nextBody then
					for _, property in { "Size", "CFrame", "Color", "Material" } do
						table.insert(
							bodyConnections,
							nextBody:GetPropertyChangedSignal(property):Connect(update)
						)
					end
				end
			end
			update()
		end

		watched[blob] = function()
			clear()
			for _, connection in bodyConnections do
				connection:Disconnect()
			end
			for _, connection in connections do
				connection:Disconnect()
			end
			watched[blob] = nil
		end
		table.insert(connections, blob:GetAttributeChangedSignal("Shape"):Connect(update))
		table.insert(connections, blob.ChildAdded:Connect(bindParts))
		table.insert(connections, blob.ChildRemoved:Connect(bindParts))
		bindParts()
	end

	map.DescendantAdded:Connect(watch)
	map.DescendantRemoving:Connect(function(instance)
		if instance:IsA("Model") then
			local stop = watched[instance]
			if stop then
				stop()
			end
		end
	end)
	for _, instance in map:GetDescendants() do
		watch(instance)
	end
end

function BigBangUI.Init()
	task.spawn(watchBlobs)
	createHud()
end

return table.freeze(BigBangUI)
