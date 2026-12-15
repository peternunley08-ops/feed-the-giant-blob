--!strict
-- Plays the uploaded skinned-rig clips (Config.Animations) on a client-side rig clone.
-- Every caller keeps its procedural motion as the fallback: a clip id of 0, Reduced Motion,
-- or a clip that fails to load leaves play() returning nil.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PopImpact = require(script.Parent.Dopamine.PopImpact)

export type Kind = "Blob" | "Baby"

local RigAnimator = {}
RigAnimator.__index = RigAnimator

export type RigAnimator = typeof(setmetatable(
	{} :: {
		kind: Kind,
		animator: Animator?,
		tracks: { [string]: AnimationTrack },
		destroyed: boolean,
	},
	RigAnimator
))

-- Skinned clips are extra motion. Reduced Motion players keep the procedural look.
function RigAnimator.enabled(): boolean
	if PopImpact.ReducedMotion() then
		return false
	end
	local settings = UserSettings():GetService("UserGameSettings") :: UserGameSettings
	local quality = settings.SavedQualityLevel.Value
	return quality == 0 or quality >= Config.Performance.NewYearMinQualityLevel
end

local function findAnimator(rig: Model): Animator?
	local controller = rig:FindFirstChildOfClass("AnimationController")
		or rig:FindFirstChildOfClass("Humanoid")
	if not controller then
		local created = Instance.new("AnimationController")
		created.Parent = rig
		controller = created
	end
	local animator = (controller :: Instance):FindFirstChildOfClass("Animator")
	if not animator then
		local created = Instance.new("Animator")
		created.Parent = controller
		animator = created
	end
	return animator
end

function RigAnimator.new(rig: Model, kind: Kind): RigAnimator
	return setmetatable({
		kind = kind,
		animator = findAnimator(rig),
		tracks = {},
		destroyed = false,
	}, RigAnimator)
end

local function clipId(kind: Kind, name: string): number
	local clips = (Config.Animations :: any)[kind]
	local id = clips and clips[name]
	return if typeof(id) == "number" then id else 0
end

-- Starts a clip from the top and returns its track, or nil when the clip is unavailable.
function RigAnimator.play(self: RigAnimator, name: string, looped: boolean): AnimationTrack?
	if self.destroyed or not RigAnimator.enabled() then
		return nil
	end
	local animator = self.animator
	local id = clipId(self.kind, name)
	if not animator or id <= 0 then
		return nil
	end
	local track = self.tracks[name]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
		animation:Destroy()
		if not ok or not loaded then
			warn(`[RigAnimator] {self.kind}.{name} failed to load: {loaded}`)
			return nil
		end
		track = loaded :: AnimationTrack
		-- Looped clips sit under one-shots so a Gulp plays over the breathing Idle.
		track.Priority = if looped
			then Enum.AnimationPriority.Idle
			else Enum.AnimationPriority.Action
		self.tracks[name] = track
	end
	local playing = track :: AnimationTrack
	playing.Looped = looped
	playing:Play(Config.Animations.FadeSeconds)
	return playing
end

function RigAnimator.stop(self: RigAnimator, name: string)
	local track = self.tracks[name]
	if track then
		track:Stop(Config.Animations.FadeSeconds)
	end
end

function RigAnimator.destroy(self: RigAnimator)
	if self.destroyed then
		return
	end
	self.destroyed = true
	for _, track in self.tracks do
		track:Stop(0)
		track:Destroy()
	end
	table.clear(self.tracks)
	self.animator = nil
end

return RigAnimator
