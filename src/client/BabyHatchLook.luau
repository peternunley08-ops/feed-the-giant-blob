--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local BabyAnims = require(ReplicatedStorage.Shared.BabyAnims)
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local Config = require(ReplicatedStorage.Shared.Config)
local BabyLooks = require(script.Parent.BabyLooks)
local RigAnimator = require(script.Parent.RigAnimator)

local BabyHatchLook = {}

local function meshColor(name: string, tint: Color3): Color3
	if name == "Body" then
		return tint
	elseif name == "EggTop" or name == "EggBottom" then
		return tint:Lerp(Color3.new(1, 1, 1), 0.42)
	elseif name:match("^FaceCheek") then
		return Color3.fromRGB(255, 118, 158)
	elseif name:match("^FaceEye") or name:match("^FaceSmile") then
		return Color3.fromRGB(30, 39, 56)
	end
	return Color3.new(1, 1, 1)
end

-- The card lasts 3.25s after Show. Reserve the final second for the original
-- species portrait with its unique markings and signature move.
local function hatch(card: GuiObject, portrait: ViewportFrame, tint: Color3)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rigs = assets and assets:FindFirstChild("Rigs")
	local source = rigs and rigs:FindFirstChild("BabyRig")
	if not (source and source:IsA("Model") and source.PrimaryPart) then
		return
	end

	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = portrait.Size
	view.ZIndex = portrait.ZIndex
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
	local shell, baby = {}, {}
	for _, part in rig:GetChildren() do
		if part:IsA("MeshPart") then
			part.Color = meshColor(part.Name, tint)
			local egg = part.Name:match("^Egg") ~= nil
			part.Transparency = if egg then 0 else 1
			table.insert(if egg then shell else baby, part)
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
		local cracked = false
		local cleared = false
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
					view.Visible = true
				end
			elseif not track.IsPlaying then
				break
			else
				local progress = track.TimePosition / track.Length
				-- Match the imported clip's split at frame 31 and landing at 44.
				if progress >= 0.5 and not cracked then
					cracked = true
					for _, part in baby do
						part.Transparency = 0
					end
				end
				if progress >= 0.68 and not cleared then
					cleared = true
					for _, part in shell do
						part.Transparency = 1
					end
				end
				local jump = math.sin(math.pi * math.clamp((progress - 0.45) / 0.32, 0, 1))
				camera.CFrame = CFrame.new(0, 1.12 + 0.8 * jump, 5)
				camera.FieldOfView = 30 + 15 * jump
			end
			RunService.PreRender:Wait()
		end
	end
	animator:destroy()
	view:Destroy()
	if portrait.Parent then
		portrait.Visible = true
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
	canvas.Parent = viewport
	pet.Parent = viewport
	viewport.Parent = card
	if reduced then
		return
	end

	task.spawn(function()
		if RigAnimator.enabled() and Config.Animations.Baby.Hatch > 0 then
			hatch(card, viewport, species.Color)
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
