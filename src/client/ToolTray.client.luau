--!strict
-- Tool tray (issue #233): shows one rounded button per owned Tool (Backpack + Character)
-- so players can equip and put away snowballs and treats while Roblox's Backpack is hidden.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PopupQueue = require(script.Parent.PopupQueue)
local Startup = require(script.Parent.Startup)
local Config = require(ReplicatedStorage.Shared.Config)
local ToolTrayMath = require(ReplicatedStorage.Shared.ToolTrayMath)

local cfg = Config.ToolTray
local player = Players.LocalPlayer
local playerGui = Startup.Wait(player, "PlayerGui", "ToolTray")
if not playerGui or not playerGui:IsA("PlayerGui") then
	return
end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "ToolTray", false, true
gui.DisplayOrder = cfg.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local tray = Instance.new("Frame")
tray.Name, tray.BackgroundTransparency, tray.Visible = "Tray", 1, false
tray.AnchorPoint = Vector2.new(1, 1)
tray.Size = UDim2.fromOffset(cfg.ButtonWidth, 0)
tray.Parent = gui

-- Fills upward from the bottom-right corner, then wraps into columns to the left.
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(cfg.ButtonWidth, cfg.ButtonHeight)
grid.CellPadding = UDim2.fromOffset(cfg.ButtonGap, cfg.ButtonGap)
grid.FillDirection = Enum.FillDirection.Vertical
grid.StartCorner = Enum.StartCorner.BottomRight
grid.HorizontalAlignment = Enum.HorizontalAlignment.Right
grid.VerticalAlignment = Enum.VerticalAlignment.Bottom
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = tray

local seenOrder: { [Tool]: number } = {}
local nextOrder, toolCount, pendingRebuild, trayBottom = 0, 0, false, cfg.BottomOffset
local lastTool: Tool? = nil
local currentBackpack: Backpack? = nil
local currentCharacter: Model? = nil
local backpackConns: { RBXScriptConnection } = {}
local characterConns: { RBXScriptConnection } = {}
local toolPropConns: { RBXScriptConnection } = {}

local function clearConns(conns: { RBXScriptConnection })
	for _, conn in conns do
		conn:Disconnect()
	end
	table.clear(conns)
end

local function updateVisibility()
	tray.Visible = toolCount > 0 and not PopupQueue.IsTopPanelOpen()
end

local function getHumanoid(): Humanoid?
	local humanoid = currentCharacter and currentCharacter:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function collectTools(): ({ Tool }, Tool?)
	local tools: { Tool } = {}
	local present: { [Tool]: boolean } = {}
	local held: Tool? = nil
	local function scan(container: Instance?, isChar: boolean)
		if not container then
			return
		end
		for _, child in container:GetChildren() do
			if child:IsA("Tool") and not present[child] then
				present[child] = true
				table.insert(tools, child)
				if isChar then
					held = child
				end
				if not seenOrder[child] then
					nextOrder += 1
					seenOrder[child] = nextOrder
				end
			end
		end
	end
	scan(currentBackpack, false)
	scan(currentCharacter, true)
	for tool in seenOrder do
		if not present[tool] then
			seenOrder[tool] = nil
		end
	end
	if held then
		lastTool = held
	elseif lastTool and not present[lastTool] then
		lastTool = nil
	end
	table.sort(tools, function(a, b)
		return seenOrder[a] < seenOrder[b]
	end)
	return tools, held
end

local function putAway()
	local humanoid = getHumanoid()
	if humanoid and currentCharacter and currentCharacter:FindFirstChildOfClass("Tool") then
		humanoid:UnequipTools()
	end
end

local function toggleTool(tool: Tool)
	local humanoid = getHumanoid()
	if not humanoid or not tool.Parent then
		return
	end
	if tool.Parent == currentCharacter then
		humanoid:UnequipTools()
	elseif tool.Parent == currentBackpack then
		lastTool = tool
		humanoid:EquipTool(tool)
	end
end

local function sizeTray()
	local rows, cols = ToolTrayMath.Grid(
		toolCount,
		gui.AbsoluteSize.X,
		gui.AbsoluteSize.Y,
		trayBottom,
		cfg.TopReserve,
		cfg.ButtonWidth,
		cfg.ButtonHeight,
		cfg.ButtonGap,
		cfg.RightMargin
	)
	grid.FillDirectionMaxCells = math.max(rows, 1)
	tray.Size = UDim2.fromOffset(
		ToolTrayMath.TrayHeight(cols, cfg.ButtonWidth, cfg.ButtonGap),
		ToolTrayMath.TrayHeight(rows, cfg.ButtonHeight, cfg.ButtonGap)
	)
end

local function positionTray()
	local clearance: number? = nil
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
	if
		touchGui
		and touchGui:IsA("ScreenGui")
		and jump
		and jump:IsA("GuiButton")
		and jump.Visible
		and jump.AbsoluteSize.Y > 0
	then
		clearance = (touchGui.AbsolutePosition.Y + touchGui.AbsoluteSize.Y)
			- jump.AbsolutePosition.Y
	end
	local bottom = ToolTrayMath.BottomOffset(
		gui.AbsoluteSize.X,
		UserInputService.PreferredInput == Enum.PreferredInput.Touch,
		clearance,
		cfg
	)
	tray.Position = UDim2.new(1, -cfg.RightMargin, 1, -bottom)
	trayBottom = bottom
	sizeTray()
end

local requestRebuild: () -> ()

local function makeButton(tool: Tool, index: number, isHeld: boolean): TextButton
	local button = Instance.new("TextButton")
	button.Name, button.LayoutOrder = "Tool_" .. tool.Name, index
	button.Size = UDim2.fromOffset(cfg.ButtonWidth, cfg.ButtonHeight)
	button.BackgroundColor3 = if isHeld then cfg.HeldColor else cfg.IdleColor
	button.Font, button.TextColor3 = Enum.Font.GothamBold, cfg.InkColor
	button.Text = ToolTrayMath.FormatCaption(tool.Name, tool.ToolTip)
	button.TextScaled, button.TextWrapped = true, true
	button.TextTruncate = Enum.TextTruncate.AtEnd

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, cfg.CornerRadius)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode, stroke.Color = Enum.ApplyStrokeMode.Border, cfg.InkColor
	stroke.Thickness = if isHeld then cfg.HeldStrokeThickness else cfg.StrokeThickness
	stroke.Parent = button

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, cfg.PaddingX), UDim.new(0, cfg.PaddingX)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, cfg.PaddingY), UDim.new(0, cfg.PaddingY)
	pad.Parent = button

	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = cfg.MinTextSize, cfg.MaxTextSize
	limit.Parent = button

	button.Activated:Connect(function()
		toggleTool(tool)
	end)
	-- Snowball counts rewrite ToolTip on every throw: update the caption in place, no rebuild.
	local function recaption()
		button.Text = ToolTrayMath.FormatCaption(tool.Name, tool.ToolTip)
	end
	table.insert(toolPropConns, tool:GetPropertyChangedSignal("Name"):Connect(recaption))
	table.insert(toolPropConns, tool:GetPropertyChangedSignal("ToolTip"):Connect(recaption))
	return button
end

local function rebuild()
	pendingRebuild = false
	if not gui.Parent then
		return
	end
	clearConns(toolPropConns)
	for _, child in tray:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local tools, held = collectTools()
	toolCount = #tools
	for index, tool in tools do
		makeButton(tool, index, tool == held).Parent = tray
	end
	sizeTray()
	updateVisibility()
end

requestRebuild = function()
	if not pendingRebuild then
		pendingRebuild = true
		task.defer(rebuild)
	end
end

local function watchContainer(container: Instance?, conns: { RBXScriptConnection })
	clearConns(conns)
	if container then
		local function onChild(child: Instance)
			if child:IsA("Tool") then
				requestRebuild()
			end
		end
		table.insert(conns, container.ChildAdded:Connect(onChild))
		table.insert(conns, container.ChildRemoved:Connect(onChild))
	end
	requestRebuild()
end

local function watchBackpack(backpack: Backpack?)
	currentBackpack = backpack
	watchContainer(backpack, backpackConns)
end

local function watchCharacter(character: Model?)
	currentCharacter = character
	watchContainer(character, characterConns)
end

player.ChildAdded:Connect(function(child)
	if child:IsA("Backpack") then
		watchBackpack(child)
	end
end)
player.ChildRemoved:Connect(function(child)
	if child == currentBackpack then
		watchBackpack(nil)
	end
end)
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
	watchCharacter(nil)
end)
PopupQueue.OnTopPanelChanged(updateVisibility)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionTray)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == cfg.PutAwayKey then
		putAway()
	elseif input.KeyCode == cfg.GamepadToggleKey and not PopupQueue.IsTopPanelOpen() then
		local tools, held = collectTools()
		local action, target = ToolTrayMath.PickGamepadTarget(tools, held, lastTool)
		if action == "unequip" then
			putAway()
		elseif action == "equip" and target then
			toggleTool(target)
		end
	end
end)
if UserInputService.TouchEnabled then
	local function watchJump(inst: Instance)
		local screen = inst:FindFirstAncestorOfClass("ScreenGui")
		if
			inst.Name == "JumpButton"
			and inst:IsA("GuiButton")
			and screen
			and screen.Name == "TouchGui"
		then
			for _, prop in { "AbsolutePosition", "AbsoluteSize", "Visible" } do
				inst:GetPropertyChangedSignal(prop):Connect(positionTray)
			end
			inst.Destroying:Connect(positionTray)
			positionTray()
		end
	end
	playerGui.DescendantAdded:Connect(watchJump)
	for _, desc in playerGui:GetDescendants() do
		watchJump(desc)
	end
end

gui.Parent = playerGui
pendingRebuild = true
watchBackpack(player:FindFirstChildOfClass("Backpack"))
watchCharacter(player.Character)
positionTray()
rebuild()
