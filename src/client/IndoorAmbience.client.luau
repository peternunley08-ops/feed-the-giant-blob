--!strict
-- Indoor/outdoor sound (issue #209). Outside, a looped wind follows the sky mood's WindVolume.
-- Stepping into a shop or home muffles the wind, fades in the room loop (fireplace for homes,
-- café murmur for shops), rings the shop bell, and sets the "Indoors" attribute that WinterSky
-- reads to stop the snow. Cosmetic and client only. Every change eases over FadeSeconds with no
-- tweens or new objects after start.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local SkyMoods = require(ReplicatedStorage.Shared.SkyMoods)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local SoundFx = require(script.Parent.SoundFx)

if not Config.Season.Christmas then
	return -- the buildings are not built, so there is nothing to step into
end

local AMB = Config.Season.Ambience
local SKY = Config.Season.Sky
local player = Players.LocalPlayer

type Loop = { sound: Sound, volume: number, level: number }

local folder = Instance.new("Folder")
folder.Name = "IndoorAmbience"
folder.Parent = SoundService

local function makeSound(id: number, looped: boolean): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. id
	sound.Looped = looped
	sound.Parent = folder
	return sound
end

local function makeLoop(id: number, volume: number): Loop
	return { sound = makeSound(id, true), volume = volume, level = 0 }
end

local wind = makeSound(AMB.SoundIds.Wind, true)
local muffle = Instance.new("EqualizerSoundEffect")
muffle.Parent = wind
local bell = makeSound(AMB.SoundIds.ShopBell, false)
bell.Volume = AMB.BellVolume
local fire = makeLoop(AMB.SoundIds.Fireplace, AMB.FireVolume)
local cafe = makeLoop(AMB.SoundIds.CafeRoom, AMB.CafeVolume)
local loops = { fire, cafe }
local grouped = false

-- SoundFx makes the SFX group in Init. Nothing plays until every sound has joined it, so SFX
-- volume, hush and mute always apply. Room checks and the "Indoors" attribute run regardless.
local function joinSfx(): boolean
	local group = SoundFx.SfxGroup()
	if not group then
		return false
	end
	for _, sound in { wind, bell, fire.sound, cafe.sound } do
		sound.SoundGroup = group
	end
	wind.Volume = 0
	wind:Play()
	return true
end

local function approach(value: number, target: number, step: number): number
	return value + math.clamp(target - value, -step, step)
end

local room: VillageHomesLayout.Slot? = nil
local indoor = 0 -- 0 outside, 1 inside; eases between
local windTarget = 0
local windLevel = 0 -- eases toward windTarget, so the wind fades in at start
local accum = math.huge

RunService.Heartbeat:Connect(function(dt)
	local justJoined = false
	if not grouped then
		grouped = joinSfx()
		justJoined = grouped
		if justJoined then
			accum = math.huge -- check the room now, so a shop entered before audio was ready rings
		end
	end
	accum += dt
	if accum >= 1 / AMB.CheckHz then
		accum = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local now = if root and root:IsA("BasePart")
			then VillageHomesLayout.inside(root.Position)
			else nil
		if grouped and now and (justJoined or not room) and now.kind ~= "Home" then
			bell.TimePosition = 0
			bell:Play()
		end
		if (now ~= nil) ~= (room ~= nil) then
			player:SetAttribute("Indoors", now ~= nil)
		end
		room = now
		local from, to, t = SkyMoods.pick(
			SKY.Moods,
			SKY.HoldSeconds,
			SKY.BlendSeconds,
			workspace:GetServerTimeNow()
		)
		windTarget = (from.WindVolume + (to.WindVolume - from.WindVolume) * t) * AMB.WindMaxVolume
	end

	if not grouped then
		return
	end
	local step = dt / AMB.FadeSeconds
	indoor = approach(indoor, if room then 1 else 0, step)
	windLevel = approach(windLevel, windTarget, step * AMB.WindMaxVolume)
	wind.Volume = windLevel * (1 - indoor * (1 - AMB.WindIndoorShare))
	muffle.MidGain = AMB.MuffleMidGain * indoor
	muffle.HighGain = AMB.MuffleHighGain * indoor
	for _, loop in loops do
		local wanted = room ~= nil and (room.kind == "Home") == (loop == fire)
		loop.level = approach(loop.level, if wanted then 1 else 0, step)
		loop.sound.Volume = loop.volume * loop.level
		if loop.level > 0 and not loop.sound.IsPlaying then
			loop.sound:Play()
		elseif loop.level == 0 and loop.sound.IsPlaying then
			loop.sound:Stop()
		end
	end
end)
