--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local BabyAnims = require(ReplicatedStorage.Shared.BabyAnims)
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local Config = require(ReplicatedStorage.Shared.Config)
local BabyLooks = require(script.Parent.BabyLooks)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local RigAnimator = require(script.Parent.RigAnimator)

local BabyHatchLook = {}

local function template(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rigs = assets and assets:FindFirstChild("Rigs")
	local source = rigs and rigs:FindFirstChild("BabyRig")
	if source and source:IsA("Model") and source.PrimaryPart then
		return source
	end
	return nil
end

-- Start warming the first reveal without blocking the menus or waiting for a hatch.
task.defer(function()
	local source = template()
	local id = Config.Animations.Baby.Hatch
	if source and id > 0 and RigAnimator.enabled() then
		local clip = Instance.new("Animation")
		clip.AnimationId = "rbxassetid://" .. id
		pcall(function()
			ContentProvider:PreloadAsync({ source, clip })
		end)
		clip:Destroy()
	end
end)

local function hatch(card: GuiObject, portrait: ViewportFrame, canvas: Frame, tint: Color3)
	local source = template()
	if not source then
		return
	end

	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = portrait.Size
	view.ZIndex = portrait.ZIndex + 2
	view.Ambient = Color3.fromRGB(210, 205, 236)
	view.Visible = false
	local camera = Instance.new("Camera")
	-- BabyRig has its pivot at the feet and faces +Z.
	camera.CFrame = CFrame.new(0, 1.12, 5)
	camera.FieldOfView = 30
	camera.Parent = view
	view.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = view
	local rig = source:Clone()
	for _, part in rig:GetChildren() do
		if part:IsA("MeshPart") then
			local egg = part.Name:match("^Egg") ~= nil
			part.Transparency = if egg then 0 else 1
			part.Color = if part.Name == "EggTop" or part.Name == "EggBottom"
				then tint:Lerp(Color3.new(1, 1, 1), 0.42)
				else Color3.new(1, 1, 1)
		end
	end
	(rig.PrimaryPart :: BasePart).Anchored = true
	rig:PivotTo(CFrame.identity)
	rig.Parent = world
	view.Parent = card

	local animator = RigAnimator.new(rig, "Baby")
	local track = animator:play("Hatch", false)
	local loaded = false
	if track then
		task.spawn(function()
			local failed = false
			local ok = pcall(function()
				ContentProvider:PreloadAsync({ rig }, function(_, status)
					if status ~= Enum.AssetFetchStatus.Success then
						failed = true
					end
				end)
			end)
			loaded = ok and not failed
		end)
		local started = os.clock()
		while card.Parent and view.Parent and RigAnimator.enabled() do
			local elapsed = os.clock() - started
			if elapsed >= Config.BabyHatchMoveSeconds * 2 then
				break
			elseif not view.Visible then
				if elapsed > Config.Animations.FadeSeconds * 3 then
					break
				end
				-- A private clip or slow mesh must never replace a working portrait.
				if loaded and track.Length > 0 and track.IsPlaying then
					track.TimePosition = 0
					track:AdjustSpeed(track.Length / (Config.BabyHatchMoveSeconds * 1.5))
					portrait.Visible = false
					canvas.Visible = false
					view.Visible = true
				end
			elseif not track.IsPlaying then
				break
			else
				local progress = track.TimePosition / track.Length
				-- Reveal the actual species behind the splitting shell, avoiding the
				-- generic rig face that clips through its body on this animation.
				if progress >= 0.68 then
					break
				end
				portrait.Visible = progress >= 0.5
				canvas.Visible = portrait.Visible
			end
			RunService.PreRender:Wait()
		end
	end
	animator:destroy()
	view:Destroy()
	if portrait.Parent then
		portrait.Visible = true
		canvas.Visible = true
	end
end

local function portraitY(camera: Camera, position: Vector3): number
	-- A ViewportFrame camera has no useful workspace ViewportSize. Project into
	-- normalized portrait coordinates using its vertical field of view.
	local point = camera.CFrame:PointToObjectSpace(position)
	local halfHeight = -point.Z * math.tan(math.rad(camera.FieldOfView) / 2)
	return 0.5 - point.Y / (2 * halfHeight)
end

function BabyHatchLook.Show(
	card: GuiObject,
	id: string,
	species: BabySpecies.Species,
	reduced: boolean
)
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(0.27, 1)
	viewport.ZIndex = card.ZIndex + 1

	local camera = Instance.new("Camera")
	camera.FieldOfView = 37
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.45, -5), Vector3.new(0, 0.4, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local pet = Instance.new("Model")
	local body = Instance.new("Part")
	body.Anchored = true
	body.Shape = Enum.PartType.Ball
	local size = Vector3.new(2, 1.7, 2)
	body.Size = size
	body.Color = species.Color
	body.Material = Enum.Material.SmoothPlastic
	body.Parent = pet
	pet.PrimaryPart = body
	BabyLooks.Apply(body, id)

	-- Viewports render 3D parts. Put the face canvas above the model as a GUI overlay.
	local face = BabyLooks.AddFace(body)
	local canvas = Instance.new("Frame")
	canvas.BackgroundTransparency = 1
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, portraitY(camera, body.Position))
	canvas.Size = UDim2.fromScale(0.56, 0.57)
	canvas.ZIndex = viewport.ZIndex + 1
	for _, child in face:GetChildren() do
		child.Parent = canvas
	end
	face:Destroy()
	-- Keep the face above the viewport even for ScreenGuis using global Z ordering.
	local overlay = Instance.new("Frame")
	overlay.Name = "HatchFace"
	overlay.BackgroundTransparency = 1
	overlay.Size = viewport.Size
	overlay.ZIndex = canvas.ZIndex
	overlay.Parent = card
	canvas.Parent = overlay
	for _, child in canvas:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex = canvas.ZIndex
		end
	end
	pet.Parent = viewport
	viewport.Parent = card
	if reduced then
		return
	end

	task.spawn(function()
		if RigAnimator.enabled() and Config.Animations.Baby.Hatch > 0 then
			hatch(card, viewport, canvas, species.Color)
		end
		if PopImpact.ReducedMotion() then
			return
		end
		local started = os.clock()
		while viewport.Parent and card.Parent do
			local elapsed = os.clock() - started
			local progress = math.min(1, elapsed / Config.BabyHatchMoveSeconds)
			local pose = BabyAnims.pose(species.Anim, progress)
			body.Size = size * Vector3.new(pose.Wide, pose.Tall, pose.Wide)
			local lift = pose.Lift * 0.53
			pet:PivotTo(CFrame.new(0, lift, 0) * CFrame.Angles(pose.Pitch, pose.Yaw, pose.Roll))
			canvas.Position = UDim2.fromScale(0.5, portraitY(camera, body.Position))
			canvas.Rotation = math.deg(-pose.Roll)
			canvas.Visible = math.cos(pose.Yaw) * math.cos(pose.Pitch) > 0.4
			if progress == 1 then
				break
			end
			RunService.PreRender:Wait()
		end
	end)
end

return table.freeze(BabyHatchLook)
