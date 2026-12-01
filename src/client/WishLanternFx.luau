--!strict
-- Draws the wish lanterns the server releases (issue #216). Each lantern's path comes from
-- WishLanternMath(start time, seed), so the server only sends one small message per release.
-- One Heartbeat loop moves every live lantern. Cosmetic only; lanterns already in the air when
-- you join are not replayed (shortcut: no history; send the live list on join if that matters).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobmasParts = require(script.Parent.BlobmasParts)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SoundFx = require(script.Parent.SoundFx)
local WishLanternMath = require(ReplicatedStorage.Shared.WishLanternMath)

local SETTINGS = Config.Season.WishDock
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local WARM_MIX = 0.5 -- how much of the lantern's own color the light keeps

type Lantern = {
	seed: number,
	part: Part,
	light: PointLight,
	start: Vector3,
	startTime: number,
	flight: WishLanternMath.Flight,
	endT: number, -- seconds after release when it has faded out (earlier if it was dropped)
}

local WishLanternFx = {}

function WishLanternFx.start(folder: Folder)
	local build = BlobmasParts.makeBuilder(folder)
	local lanterns: { Lantern } = {}
	local released = ReplicatedStorage:WaitForChild("Remotes")
		:WaitForChild(RemoteNames.WishLanternReleased)
	assert(released:IsA("RemoteEvent"), "WishLanternReleased must be a RemoteEvent")

	released.OnClientEvent:Connect(
		function(
			colorIndex: number,
			start: Vector3,
			startTime: number,
			seed: number,
			droppedSeed: number
		)
			local preset = SETTINGS.Colors[colorIndex]
			local flight = WishLanternMath.flight(seed, start, SETTINGS)
			local t = workspace:GetServerTimeNow() - startTime
			if not preset or t >= flight.duration then
				return
			end
			local part = build.part(
				BlobmasParts.Ball,
				SETTINGS.LanternSize,
				CFrame.new(start),
				preset.Color,
				Enum.Material.Neon
			)
			local light = Instance.new("PointLight")
			light.Color = WARM_GLOW:Lerp(preset.Color, WARM_MIX)
			light.Brightness = SETTINGS.LightBrightness
			light.Range = SETTINGS.LightRange
			light.Shadows = false
			light.Parent = part
			table.insert(lanterns, {
				seed = seed,
				part = part,
				light = light,
				start = start,
				startTime = startTime,
				flight = flight,
				endT = flight.duration,
			})
			SoundFx.Play("WishRelease", start)

			-- The server's cap dropped the oldest lantern: let it fade out now, on its own clock.
			for _, item in lanterns do
				if item.seed == droppedSeed then
					item.endT =
						math.min(item.endT, startTime - item.startTime + SETTINGS.FadeSeconds)
				end
			end
		end
	)

	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		for i = #lanterns, 1, -1 do
			local item = lanterns[i]
			local t = now - item.startTime
			if t >= item.endT then
				item.part:Destroy()
				table.remove(lanterns, i)
			else
				local pos, roll = WishLanternMath.pose(item.flight, item.start, t, SETTINGS)
				item.part.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, roll)
				local fade = WishLanternMath.fade(t, item.endT, SETTINGS.FadeSeconds)
				item.part.Transparency = fade
				item.light.Brightness = SETTINGS.LightBrightness * (1 - fade)
			end
		end
	end)
end

return WishLanternFx
