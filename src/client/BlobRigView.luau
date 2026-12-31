--!strict
-- The client-only round blob replaces the procedural copy only after its assets load.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RigAnimator = require(script.Parent.RigAnimator)

local BlobRigView = {}

export type View = {
	render: (CFrame, number, Color3?) -> (),
	mouth: () -> Vector3?,
	pause: () -> (),
	play: (string, number?) -> (),
	destroy: () -> (),
}

function BlobRigView.new(blob: Model, visual: Model, glow: Highlight, height: number): View?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rigs = assets and assets:FindFirstChild("Rigs")
	local source = rigs and rigs:FindFirstChild("BlobRig")
	local shape = visual:FindFirstChild("Shape")
	if not source or not source:IsA("Model") or not source.PrimaryPart or not shape then
		return nil
	end
	local body = source:FindFirstChild("Body")
	if not body or not body:IsA("MeshPart") then
		return nil
	end
	local clips = Config.Animations.Blob
	if not (clips.Idle > 0 and clips.Gulp > 0 and clips.MegaPop > 0 and clips.TierUp > 0) then
		return nil
	end

	local model = source:Clone()
	-- All four imported clips already translate the belly from the body origin.
	-- Adding the bind translation again puts it in front of the mouth.
	local belly = model:FindFirstChild("BellyMotor6D", true)
	if belly and belly:IsA("Motor6D") then
		belly.C0 = belly.C0.Rotation
	end
	local baseScale = model:GetScale() * height / body.Size.Y
	local skins: { [BasePart]: MeshPart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = part == model.PrimaryPart
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = not part.Anchored
			part.LocalTransparencyModifier = 1
			local original = shape:FindFirstChild(part.Name)
			if part:IsA("MeshPart") and original and original:IsA("BasePart") then
				skins[original] = part
			end
		end
	end
	for _, part in shape:GetChildren() do
		if part:IsA("BasePart") and not skins[part] then
			model:Destroy()
			return nil
		end
	end

	local mouth = model:FindFirstChild("Mouth")
	local animator = RigAnimator.new(model, "Blob")
	local idle: AnimationTrack? = nil
	local popTrack: AnimationTrack? = nil
	local stretchTime = 0
	local showing = false
	local loaded = false
	local loading = false
	local function show(enabled: boolean)
		if showing == enabled then
			return
		end
		showing = enabled
		glow.Adornee = if enabled then model else shape
		for original, skin in skins do
			original.LocalTransparencyModifier = if enabled then 1 else 0
			skin.LocalTransparencyModifier = if enabled then 0 else 1
		end
	end

	local function preload()
		local success = true
		local ok = pcall(function()
			ContentProvider:PreloadAsync({ model }, function(_, status)
				if status ~= Enum.AssetFetchStatus.Success then
					success = false
				end
			end)
		end)
		loaded = ok and success
	end

	local function pause()
		show(false)
		if popTrack then
			popTrack:Stop(0)
			popTrack = nil
		end
		if idle then
			idle:AdjustSpeed(0)
		end
		model.Parent = nil
	end

	local function render(pose: CFrame, scale: number, flash: Color3?)
		if not RigAnimator.enabled() or blob:GetAttribute("Shape") ~= "Round" then
			if model.Parent then
				pause()
			end
			return
		end
		if not loading then
			loading = true
			task.spawn(preload)
		end
		if not loaded then
			return
		end
		if not model.Parent then
			model.Parent = visual
			idle = animator:play("Idle", true)
		end
		if not idle or idle.Length <= 0 or not idle.IsPlaying then
			show(false)
			return
		end

		-- The clip may finish loading after Play. Sample the pose on our wind-up
		-- clock so a cold load cannot shift the squash past the burst.
		local pop = popTrack
		if pop and pop.Length > 0 then
			if flash then
				pop.TimePosition = math.clamp(
					Config.MegaPop.StretchAt + math.min(0, os.clock() - stretchTime),
					0,
					pop.Length
				)
			else
				pop:Stop(0)
				popTrack = nil
			end
		end
		-- The FBX faces -Z, while BlobTemplate faces +Z. Both pivots are at the floor.
		local target = baseScale * scale
		if math.abs(model:GetScale() - target) > target * 0.001 then
			model:ScaleTo(target)
		end
		model:PivotTo(pose * CFrame.Angles(0, math.pi, 0))
		for original, skin in skins do
			local flashBody = original.Name == "Body" or original.Name == "Belly"
			local color = if flash and flashBody then flash else original.Color
			-- The imported meshes are untextured. Respect any authored PBR maps added later.
			local surface = skin:FindFirstChildOfClass("SurfaceAppearance")
			if surface then
				surface.Color = color
			else
				skin.Color = color
			end
		end
		show(true)
	end

	local function play(name: string, seconds: number?)
		if not showing then
			return
		end
		local track = animator:play(name, false)
		if track and seconds then
			popTrack = track
			stretchTime = os.clock() + seconds
			track:AdjustSpeed(0)
		end
	end

	return {
		mouth = function()
			return if showing and mouth and mouth:IsA("MeshPart") then mouth.Position else nil
		end,
		pause = pause,
		render = render,
		play = play,
		destroy = function()
			animator:destroy()
			model:Destroy()
		end,
	}
end

return table.freeze(BlobRigView)
