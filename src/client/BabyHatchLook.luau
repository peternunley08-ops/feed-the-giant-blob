--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BabyAnims = require(ReplicatedStorage.Shared.BabyAnims)
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local Config = require(ReplicatedStorage.Shared.Config)
local BabyLooks = require(script.Parent.BabyLooks)

local BabyHatchLook = {}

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
