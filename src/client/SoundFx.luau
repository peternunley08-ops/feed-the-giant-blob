--!strict
-- Every sound in the game. Client only and purely cosmetic: it listens to the
-- attributes and remotes the server already sends and never asks the server for anything.
--
-- Each event owns a small pool of Sounds made once at start, so rapid throws reuse
-- the same few voices instead of stacking new ones. World sounds sit on an attachment
-- moved to the blob, so you mostly hear your own plot.

local Startup = require(script.Parent.Startup)

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local Hud = require(script.Parent.HudController)

type SoundEvent = {
	Id: number,
	Volume: number,
	PlaybackSpeed: number,
	Jitter: number?,
	MaxConcurrent: number,
	MinInterval: number?,
	StopAfter: number?,
	Group: string,
	World: boolean?,
}
type Voice = { sound: Sound, anchor: Attachment?, volume: number, stopAt: number? }
type Pool = { event: SoundEvent, voices: { Voice }, nextIndex: number, lastPlayed: number }

local Mix = Config.SoundMix
local Music = Config.Music
local MegaPop = Config.MegaPop
local events = (Config.Sounds :: any) :: { [string]: SoundEvent }
local player = Players.LocalPlayer
local random = Random.new()

local SoundFx = {}
local pools: { [string]: Pool } = {}
local groups: { [string]: SoundGroup } = {}
local timed: { [Voice]: true? } = {}
local started = false

local function assetId(id: number): string
	return "rbxassetid://" .. id
end

local function makeGroup(name: string, volume: number)
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = volume
	group.Parent = SoundService
	groups[name] = group
end

local function makeVoice(event: SoundEvent, name: string, folder: Folder): Voice
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = assetId(event.Id)
	sound.Volume = event.Volume
	sound.PlaybackSpeed = event.PlaybackSpeed
	sound.SoundGroup = groups[event.Group] or groups.SFX
	local anchor: Attachment? = nil
	if event.World then
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Parent = workspace.Terrain
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = Mix.RollOffMin
		sound.RollOffMaxDistance = Mix.RollOffMax
		sound.Parent = attachment
		anchor = attachment
	else
		-- A Sound with no position plays in 2D.
		sound.Parent = folder
	end
	return { sound = sound, anchor = anchor, volume = event.Volume, stopAt = nil }
end

local function buildPools(): { Instance }
	local folder = Instance.new("Folder")
	folder.Name = "SoundFx"
	folder.Parent = SoundService
	local all: { Instance } = {}
	for name, event in events do
		local pool: Pool = { event = event, voices = {}, nextIndex = 1, lastPlayed = -math.huge }
		for _ = 1, math.max(1, event.MaxConcurrent) do
			local voice = makeVoice(event, name, folder)
			table.insert(pool.voices, voice)
			table.insert(all, voice.sound)
		end
		pools[name] = pool
	end
	return all
end

local function preload(instances: { Instance }, what: string)
	task.spawn(function()
		local ok, message = pcall(function()
			ContentProvider:PreloadAsync(instances)
		end)
		if not ok then
			warn(("[SoundFx] %s preload failed: %s"):format(what, tostring(message)))
		end
	end)
end

-- A free voice if there is one, else the oldest, so overlap stays capped.
local function takeVoice(pool: Pool): Voice
	for _, voice in pool.voices do
		if not voice.sound.IsPlaying then
			return voice
		end
	end
	local voice = pool.voices[pool.nextIndex]
	pool.nextIndex = pool.nextIndex % #pool.voices + 1
	return voice
end

-- Plays one event. `at` places a world sound; `volumeScale` makes it louder or quieter and
-- `speedScale` shifts its pitch (both default to 1).
function SoundFx.Play(
	name: string,
	at: Vector3?,
	volumeScale: number?,
	speedScale: number?,
	fixedPitch: boolean?
)
	local pool = pools[name]
	if not pool then
		return
	end
	local event = pool.event
	local now = os.clock()
	if now - pool.lastPlayed < (event.MinInterval or 0) then
		return
	end
	pool.lastPlayed = now
	local voice = takeVoice(pool)
	local jitter = if fixedPitch then 0 else event.Jitter or 0
	voice.volume = event.Volume * (volumeScale or 1)
	voice.sound.Volume = voice.volume
	voice.sound.PlaybackSpeed = event.PlaybackSpeed
		* (speedScale or 1)
		* (1 + random:NextNumber(-jitter, jitter))
	if voice.anchor then
		local camera = workspace.CurrentCamera
		voice.anchor.WorldPosition = at or (if camera then camera.Focus.Position else Vector3.zero)
	end
	if event.StopAfter then
		voice.stopAt = now + event.StopAfter
		timed[voice] = true
	else
		voice.stopAt = nil
		timed[voice] = nil
	end
	voice.sound.TimePosition = 0
	voice.sound:Play()
end

-- Plays only if this event has been quiet for a while (used for server auto-throws).
function SoundFx.PlayIfQuiet(name: string, seconds: number)
	local pool = pools[name]
	if pool and os.clock() - pool.lastPlayed >= seconds then
		SoundFx.Play(name)
	end
end

local function comboPitch(hits: number): number
	local steps = Config.Dopamine.ComboSteps
	return 2 ^ (steps[math.clamp(hits, 1, #steps)] / 12)
end

function SoundFx.CoinDing(note: number)
	SoundFx.Play("CoinDing", nil, nil, comboPitch(note), true)
end

function SoundFx.Chomp(at: Vector3, isMine: boolean, hits: number?)
	local scale = if isMine then 1 else Mix.OtherBlobVolume
	local pitch = if Config.Dopamine.Enabled and hits and hits > 0 then comboPitch(hits) else nil
	SoundFx.Play("Chomp", at, scale, pitch, pitch ~= nil)
	SoundFx.Play("Boing", at, scale)
end

-- The POP is four layers: crack, splat, a short cheer and the coin shower. Your own POP
-- plays them louder (MegaPop.MineVolume) over a slowed, low copy of the balloon pop.
local POP_LAYERS = table.freeze({ "PopBalloon", "PopSplat", "PopCheer", "CoinShower" })
local duckUntil = 0
local duckLevel = Music.DuckVolume
local riserMutedUntil = 0
local riserPeakUntil = 0
local hushUntil = 0

function SoundFx.HitStop(seconds: number)
	riserPeakUntil = 0
	hushUntil = math.max(hushUntil, os.clock() + seconds)
	riserMutedUntil = math.max(riserMutedUntil, hushUntil)
end

-- Lowers the music to `level` (share of its volume) for `seconds`. A deeper or longer duck
-- already running wins, so overlapping POPs never pop the music back up early.
function SoundFx.Duck(seconds: number, level: number?)
	local now = os.clock()
	local wanted = level or Music.DuckVolume
	if now >= duckUntil then
		duckLevel = wanted
	else
		duckLevel = math.min(duckLevel, wanted)
	end
	duckUntil = math.max(duckUntil, now + seconds)
end

-- The Mega POP wind-up on your own blob: the riser jumps to its loudest, highest note and
-- the music starts to dip before the burst.
function SoundFx.WindUp(seconds: number)
	riserPeakUntil = os.clock() + seconds
	riserMutedUntil = 0
	SoundFx.Duck(seconds + MegaPop.DuckSeconds, MegaPop.DuckVolume)
end

function SoundFx.Pop(at: Vector3, isMine: boolean)
	local scale = if isMine then MegaPop.MineVolume else Mix.OtherBlobVolume
	for _, name in POP_LAYERS do
		SoundFx.Play(name, at, scale)
	end
	if isMine then
		SoundFx.Play("PopBalloon", at, MegaPop.BoomVolume, MegaPop.BoomSpeed)
		SoundFx.Duck(MegaPop.DuckSeconds, MegaPop.DuckVolume)
		riserPeakUntil = 0
		riserMutedUntil = os.clock() + MegaPop.DuckSeconds
	end
end

-- Fades out sounds with StopAfter (the long cheer) without making tweens.
local function updateTimed(now: number)
	for voice in timed do
		local stopAt = voice.stopAt
		if not stopAt or not voice.sound.IsPlaying then
			timed[voice] = nil
		elseif now >= stopAt then
			local left = 1 - (now - stopAt) / Mix.FadeSeconds
			if left <= 0 then
				voice.sound:Stop()
				timed[voice] = nil
			else
				voice.sound.Volume = voice.volume * left
			end
		end
	end
end

-- The looped "filling up" riser on your own blob: louder and higher as it fills.
local riserVolume = 0
local riserBody: BasePart? = nil
local riserLookupAt = 0
local function updateRiser(now: number, dt: number)
	local pool = pools.Riser
	local voice = pool and pool.voices[1]
	local anchor = voice and voice.anchor
	if not pool or not voice or not anchor then
		return
	end
	local mass = player:GetAttribute("Mass")
	local popMass = player:GetAttribute("PopMass")
	if now >= riserLookupAt then
		riserLookupAt = now + Config.BlobLife.ScanInterval
		riserBody = Hud.FindBlob(player)
	end
	local body = riserBody
	local fill, active = 0, false
	if
		typeof(mass) == "number"
		and typeof(popMass) == "number"
		and popMass > 0
		and body
		and body:IsDescendantOf(workspace)
	then
		local ratio = mass / popMass
		active = ratio >= Mix.RiserStarts and now >= riserMutedUntil
		fill = math.clamp((ratio - Mix.RiserStarts) / (1 - Mix.RiserStarts), 0, 1)
		anchor.WorldPosition = body.Position
	end
	-- The server has already reset Mass during the wind-up, so the peak ignores it.
	local peaking = now < riserPeakUntil
	local target = if peaking
		then pool.event.Volume * MegaPop.RiserPeakVolume
		elseif active then pool.event.Volume * (0.4 + 0.6 * fill)
		else 0
	if peaking then
		active = true
		riserVolume += (target - riserVolume) * (1 - math.exp(-MegaPop.RiserPeakFade * dt))
	elseif now < riserMutedUntil then
		riserVolume = 0
	else
		riserVolume += (target - riserVolume) * (1 - math.exp(-Mix.RiserFade * dt))
	end
	local sound = voice.sound
	sound.Volume = riserVolume
	sound.PlaybackSpeed = if peaking
		then MegaPop.RiserPeakSpeed
		else pool.event.PlaybackSpeed + (Mix.RiserTopSpeed - pool.event.PlaybackSpeed) * fill
	if active and not sound.IsPlaying then
		sound.Looped = true
		sound:Play()
	elseif sound.IsPlaying and target == 0 and riserVolume < 0.01 then
		sound:Stop()
	end
end

-- Background music: two Sounds take turns so each track crossfades into the next.
local musicOn = true
local trackIndex = random:NextInteger(1, #Music.Tracks)
local decks: { Sound } = {}
local live = 1
local fadeStartedAt: number? = nil
local duck = 1

local function nextTrack(index: number): number
	return index % #Music.Tracks + 1
end

local function cueNext()
	local idle = decks[3 - live]
	idle.SoundId = assetId(Music.Tracks[nextTrack(trackIndex)])
	preload({ idle }, "Music")
end

local function startCrossfade(now: number)
	local idle = decks[3 - live]
	idle.Volume = 0
	idle.TimePosition = 0
	idle:Play()
	fadeStartedAt = now
end

local function finishCrossfade()
	decks[live]:Stop()
	live = 3 - live
	trackIndex = nextTrack(trackIndex)
	fadeStartedAt = nil
	decks[live].Volume = Music.Volume
	cueNext()
end

local function updateMusic(now: number, dt: number)
	local duckTarget = if now < duckUntil then duckLevel else 1
	duck += (duckTarget - duck) * (1 - math.exp(-Music.DuckFade * dt))
	if not musicOn then
		return
	end
	local current = decks[live]
	local startedAt = fadeStartedAt
	if startedAt then
		local progress = math.clamp((now - startedAt) / Music.CrossfadeSeconds, 0, 1)
		current.Volume = Music.Volume * (1 - progress)
		decks[3 - live].Volume = Music.Volume * progress
		if progress >= 1 then
			finishCrossfade()
		end
	elseif
		current.TimeLength > 0
		and current.TimeLength - current.TimePosition <= Music.CrossfadeSeconds
	then
		startCrossfade(now)
	end
end

local function setMusic(enabled: boolean)
	musicOn = enabled
	-- Kept for this session only; saving it across visits would need server data.
	player:SetAttribute("MusicOn", enabled)
	if fadeStartedAt then
		finishCrossfade()
	end
	local current = decks[live]
	if not enabled then
		current:Pause()
		return
	end
	current.Volume = Music.Volume
	if current.TimePosition > 0 then
		current:Resume()
	else
		current:Play()
	end
end

local function buildMusic()
	for index = 1, 2 do
		local deck = Instance.new("Sound")
		deck.Name = "MusicDeck" .. index
		deck.Volume = Music.Volume
		deck.SoundGroup = groups.Music
		deck.Parent = SoundService
		-- If a track ends before the crossfade could start, move straight on.
		deck.Ended:Connect(function()
			if musicOn and index == live and not fadeStartedAt then
				startCrossfade(os.clock())
			end
		end)
		decks[index] = deck
	end
	decks[live].SoundId = assetId(Music.Tracks[trackIndex])
	cueNext()
end

local function addMusicButton(gui: Instance)
	local button = Instance.new("TextButton")
	button.Name = "MusicButton"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -8, 0, 86)
	-- 76 wide so it clears the Daily button (ends at x = 272) on a 360 px phone.
	button.Size = UDim2.fromOffset(76, 44)
	button.BackgroundColor3 = Color3.fromRGB(56, 44, 87)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	local textSizeConstraint = Instance.new("UITextSizeConstraint")
	textSizeConstraint.MaxTextSize = 14
	textSizeConstraint.MinTextSize = 12
	textSizeConstraint.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = button
	local function refresh()
		button.Text = if musicOn then "Music: On" else "Music: Off"
	end
	button.Activated:Connect(function()
		setMusic(not musicOn)
		refresh()
	end)
	refresh()
	button.Parent = gui
end

-- One click for every HUD button, including ones other modules add later.
local function hookClicks(gui: Instance)
	local function hook(descendant: Instance)
		if descendant:IsA("GuiButton") then
			descendant.Activated:Connect(function()
				-- Menu panels (StoreUI) play their own open/close click.
				if not descendant:GetAttribute("PanelSound") then
					SoundFx.Play("Click")
				end
			end)
		end
	end
	gui.DescendantAdded:Connect(hook)
	for _, descendant in gui:GetDescendants() do
		hook(descendant)
	end
end

-- Calls `onRise` whenever a number attribute goes up (not when it first loads).
local function onIncrease(
	target: Instance,
	attribute: string,
	onRise: () -> ()
): RBXScriptConnection
	local previous = target:GetAttribute(attribute)
	return target:GetAttributeChangedSignal(attribute):Connect(function()
		local value = target:GetAttribute(attribute)
		if typeof(previous) == "number" and typeof(value) == "number" and value > previous then
			onRise()
		end
		previous = value
	end)
end

local function watchTiers()
	local connections: { [Player]: RBXScriptConnection } = {}
	local function watch(owner: Player)
		connections[owner] = onIncrease(owner, "Tier", function()
			task.delay(Mix.TierDelay, function()
				local body = Hud.FindBlob(owner)
				if body then
					local scale = if owner == player then 1 else Mix.OtherBlobVolume
					SoundFx.Play("TierFanfare", body.Position, scale)
					SoundFx.Play("TierSparkle", body.Position, scale)
				end
			end)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(owner)
		local connection = connections[owner]
		if connection then
			connection:Disconnect()
			connections[owner] = nil
		end
	end)
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
end

local function watchLocalRewards()
	local function upgrade()
		SoundFx.Play("Upgrade")
	end
	onIncrease(player, "FoodLevel", upgrade)
	onIncrease(player, "ArmLevel", upgrade)
	local wasReady = player:GetAttribute("DailyReady")
	player:GetAttributeChangedSignal("DailyReady"):Connect(function()
		local ready = player:GetAttribute("DailyReady")
		if wasReady == true and ready == false then
			SoundFx.Play("Daily")
		end
		wasReady = ready
	end)
end

-- The SFX group (nil until Init runs), for client sounds that should follow the SFX volume and hush.
function SoundFx.SfxGroup(): SoundGroup?
	return groups.SFX
end

function SoundFx.Init()
	if started then
		return
	end
	started = true
	makeGroup("SFX", Mix.SfxVolume)
	makeGroup("UI", Mix.UiVolume)
	makeGroup("Music", 1)
	local all = buildPools()
	buildMusic()
	table.insert(all, decks[live])
	preload(all, "Sound")
	musicOn = player:GetAttribute("MusicOn") ~= false
	if musicOn then
		decks[live]:Play()
	end

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local hush = if now < hushUntil then Config.Dopamine.HushVolume else 1
		groups.SFX.Volume = Mix.SfxVolume * hush
		updateTimed(now)
		updateRiser(now, dt)
		updateMusic(now, dt)
		groups.Music.Volume = duck * hush
	end)
	watchTiers()
	watchLocalRewards()

	task.spawn(function()
		local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "SoundFx"), "BlobHUD", "SoundFx")
		if gui then
			hookClicks(gui)
			addMusicButton(gui)
		end
	end)
end

return table.freeze(SoundFx)
