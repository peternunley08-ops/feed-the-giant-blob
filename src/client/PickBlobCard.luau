--!strict
-- First-join starter blob picker (issue #300): right after the Welcome card on a player's first
-- join only, shows 4 starter looks with live previews, a check mark on the chosen one, a big
-- green Ok! button, and a close/skip X (which picks Classic Pink).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local PopupQueue = require(script.Parent.PopupQueue)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local UiStyle = require(script.Parent.UiStyle)

local ID, CLOSE_ACTION = "PickBlob", "PickBlobCardClose"
local PAD = Config.Ui.CardPadPx
local SELECTED_STROKE = Color3.fromRGB(32, 180, 93)
local SELECTED_BG = Color3.fromRGB(238, 255, 244)

local settings = Config.StarterBlobs
local player = Players.LocalPlayer
local PickBlobCard = {}

local gui: ScreenGui? = nil
local closeBinding: (() -> ())? = nil

type Tile = {
	id: string,
	color: Color3,
	button: TextButton,
	stroke: UIStroke,
	check: TextLabel,
	scale: UIScale,
	viewport: ViewportFrame,
	swatch: Frame,
}

local function make(className: string, parent: Instance?, props: { [string]: any }): any
	local inst: any = Instance.new(className)
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local function makeText(
	parent: Instance,
	value: string,
	maxPx: number,
	props: { [string]: any }
): TextLabel
	local label: TextLabel = make("TextLabel", parent, props)
	label.BackgroundTransparency = 1
	label.Font = UiStyle.Font
	label.Text = value
	label.TextColor3 = UiStyle.Ink
	label.TextScaled = true
	make("UITextSizeConstraint", label, { MaxTextSize = maxPx })
	return label
end

local function makeCandy(
	parent: Instance,
	name: string,
	text: string,
	kind: string,
	props: { [string]: any }
): TextButton
	local button: TextButton = make("TextButton", parent, props)
	button.Name = name
	button.Text = text
	UiStyle.Candy(button, kind)
	return button
end

local function sendPick(id: string)
	task.spawn(function()
		local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "PickBlobCard")
		local remote = remotes
			and Startup.Wait(remotes, RemoteNames.PickStarterBlob, "PickBlobCard")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(id)
		end
	end)
end

local function populatePreviews(screen: ScreenGui, tiles: { Tile })
	local map = workspace:WaitForChild("Map", Config.Welcome.LoadingWaitSeconds)
	local templates = map and map:WaitForChild("Templates", Config.Welcome.LoadingWaitSeconds)
	local template = templates and templates:FindFirstChild("BlobTemplate")
	if not screen.Parent or not template or not template:IsA("Model") then
		return
	end
	for _, tile in tiles do
		local blob = template:Clone()
		local body = blob:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			body.Color = tile.color
		end
		blob:PivotTo(CFrame.new())
		local box, size = blob:GetBoundingBox()
		blob.Parent = tile.viewport
		local camera: Camera = make("Camera", tile.viewport, {
			FieldOfView = 40,
			CFrame = CFrame.lookAt(box.Position + Vector3.new(0, 0, size.Y * 1.9), box.Position),
		})
		tile.viewport.CurrentCamera = camera
		tile.swatch.Visible = false
	end
end

local function bounceTile(scale: UIScale)
	if PopImpact.ReducedMotion() then
		scale.Scale = 1
		return
	end
	scale.Scale = settings.BounceScale
	TweenService:Create(
		scale,
		TweenInfo.new(settings.BounceSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

local function makeTile(
	parent: Instance,
	index: number,
	id: string,
	name: string,
	color: Color3
): Tile
	local col, row, halfGap = (index - 1) % 2, math.floor((index - 1) / 2), math.floor(PAD / 2)
	local button: TextButton = make("TextButton", parent, {
		Name = id,
		Position = UDim2.new(col * 0.5, col * halfGap, row * 0.5, row * halfGap),
		Size = UDim2.new(0.5, -halfGap, 0.5, -halfGap),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "",
	})
	UiStyle.Round(button, UiStyle.InnerRadius())
	local stroke = UiStyle.Outline(button)
	local scale: UIScale = make("UIScale", button, {})

	local viewport: ViewportFrame = make("ViewportFrame", button, {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 0.74, 0),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightDirection = Vector3.new(-1, -1, -1),
	})
	-- Fallback colour circle while BlobTemplate loads.
	local swatch: Frame = make("Frame", button, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.45, 0.52),
		BackgroundColor3 = color,
	})
	UiStyle.Round(swatch)
	UiStyle.Outline(swatch)
	make("UIAspectRatioConstraint", swatch, {})

	makeText(button, name, 18, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -10, 0.24, 0),
	})
	local check: TextLabel = make("TextLabel", button, {
		Name = "Check",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = SELECTED_STROKE,
		Font = UiStyle.Font,
		Text = utf8.char(0x2713),
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 18,
		Visible = false,
	})
	UiStyle.Round(check)
	UiStyle.Outline(check)

	return {
		id = id,
		color = color,
		button = button,
		stroke = stroke,
		check = check,
		scale = scale,
		viewport = viewport,
		swatch = swatch,
	}
end

local function build(): ScreenGui
	local screen: ScreenGui = make("ScreenGui", nil, {
		Name = "PickBlobCard",
		ResetOnSpawn = false,
		DisplayOrder = 15, -- same layer as WelcomeCard
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	make("Frame", screen, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UiStyle.Ink,
		BackgroundTransparency = 0.45,
		Active = true,
	})
	local holder: Frame = make("Frame", screen, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.92),
		BackgroundTransparency = 1,
	})
	make("UISizeConstraint", holder, { MaxSize = settings.MaxSize })
	local pop: UIScale = make("UIScale", holder, {})

	local under: Frame = make("Frame", holder, { Size = UDim2.fromScale(1, 1), Rotation = -3 })
	UiStyle.Card(under)
	under.BackgroundColor3 = Color3.new(1, 1, 1)
	local card: Frame = make("Frame", holder, { Name = "Card", Size = UDim2.fromScale(1, 1) })
	UiStyle.Card(card)

	local titleStrip: Frame = make("Frame", card, {
		Position = UDim2.fromOffset(PAD, PAD),
		Size = UDim2.new(1, -2 * PAD, 0, settings.TitlePx),
		BackgroundColor3 = Color3.new(1, 1, 1),
	})
	UiStyle.Round(titleStrip, UiStyle.InnerRadius())
	UiStyle.Outline(titleStrip)
	UiStyle.Gradient(titleStrip, "gold")

	local closeSize = Config.Ui.CloseButtonPx
	makeText(titleStrip, "PICK YOUR BLOB!", 36, {
		Position = UDim2.fromOffset(closeSize + 8, 4),
		Size = UDim2.new(1, -(closeSize * 2 + 16), 1, -8),
	})
	local close = makeCandy(titleStrip, "Close", "X", "red", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(closeSize, closeSize),
	})

	local middleTop = PAD * 2 + settings.TitlePx
	local grid: Frame = make("Frame", card, {
		Position = UDim2.fromOffset(PAD, middleTop),
		Size = UDim2.new(1, -2 * PAD, 1, -(middleTop + settings.ButtonPx + PAD * 2)),
		BackgroundTransparency = 1,
	})

	local selectedId, closing = settings.DefaultId, false
	local tiles: { Tile } = {}
	local function refreshSelection()
		for _, tile in tiles do
			local active = tile.id == selectedId
			tile.check.Visible = active
			tile.stroke.Color = if active then SELECTED_STROKE else UiStyle.Ink
			tile.stroke.Thickness = if active then Config.Ui.StrokePx + 1 else Config.Ui.StrokePx
			tile.button.BackgroundColor3 = if active then SELECTED_BG else Color3.new(1, 1, 1)
		end
	end
	for index, look in settings.Looks do
		local tile = makeTile(grid, index, look.Id, look.Name, look.Color)
		table.insert(tiles, tile)
		tile.button.Activated:Connect(function()
			if closing then
				return
			end
			selectedId = tile.id
			refreshSelection()
			SoundFx.Play("Click")
			bounceTile(tile.scale)
		end)
	end
	refreshSelection()

	local okButton = makeCandy(card, "Ok", "Ok!", "green", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, -PAD),
		Size = UDim2.new(1, -2 * PAD, 0, settings.ButtonPx),
	})
	local okFace = okButton:FindFirstChild("Face")
	local okLimit = okFace and okFace:FindFirstChildOfClass("UITextSizeConstraint")
	if okLimit then
		okLimit.MaxTextSize = 32
	end

	local function dismiss(pickId: string, skipped: boolean)
		if closing then
			return
		end
		closing = true
		sendPick(pickId)
		if skipped then
			SoundFx.Play("Click", nil, nil, Config.Ui.PanelCloseSpeed, true)
		else
			SoundFx.Play("DexNew")
		end
		ContextActionService:UnbindAction(CLOSE_ACTION)
		closeBinding = nil
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
			GuiService.SelectedObject = nil
		end
		local function finish()
			screen:Destroy()
			gui = nil
			PopupQueue.Closed(ID)
		end
		if PopImpact.ReducedMotion() then
			finish()
			return
		end
		local shrink = TweenService:Create(
			pop,
			TweenInfo.new(
				Config.Ui.PanelCloseSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			),
			{ Scale = Config.Ui.PanelStartScale }
		)
		shrink.Completed:Connect(finish)
		shrink:Play()
	end

	okButton.Activated:Connect(function()
		dismiss(selectedId, false)
	end)
	close.Activated:Connect(function()
		dismiss(settings.DefaultId, true)
	end)
	screen.Destroying:Connect(function()
		ContextActionService:UnbindAction(CLOSE_ACTION)
	end)

	local function bindClose()
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, inputState)
			if inputState ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			dismiss(settings.DefaultId, true)
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	end
	closeBinding = bindClose
	bindClose()

	screen.Parent = player:WaitForChild("PlayerGui")
	SoundFx.Play("Click")
	task.spawn(populatePreviews, screen, tiles)
	if not PopImpact.ReducedMotion() then
		pop.Scale = Config.Ui.PanelStartScale
		TweenService:Create(
			pop,
			TweenInfo.new(
				Config.Ui.PanelPopSeconds,
				Enum.EasingStyle.Back,
				Enum.EasingDirection.Out
			),
			{ Scale = 1 }
		):Play()
	end
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = okButton
	end
	return screen
end

local function open()
	if gui then
		return
	end
	if player:GetAttribute("StarterBlob") ~= "" then
		PopupQueue.Closed(ID)
		return
	end
	gui = build()
end

local function suspend(isSuspended: boolean)
	if gui then
		gui.Enabled = not isSuspended
	end
	if isSuspended then
		ContextActionService:UnbindAction(CLOSE_ACTION)
	elseif closeBinding then
		closeBinding()
	end
end

function PickBlobCard.Init()
	task.spawn(function()
		local deadline = os.clock() + 20
		while player:GetAttribute("StarterBlob") == nil and os.clock() < deadline do
			task.wait(0.1)
		end
		if player:GetAttribute("StarterBlob") ~= "" then
			return
		end
		PopupQueue.Request(ID, open, nil, suspend)
		player:GetAttributeChangedSignal("StarterBlob"):Connect(function()
			if player:GetAttribute("StarterBlob") ~= "" then
				PopupQueue.Cancel(ID)
			end
		end)
	end)
end

return table.freeze(PickBlobCard)
