--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["WonderMath.spec"])()

local Config = require(script.Parent.Config)
local WonderMath = require(script.Parent.WonderMath)

return function()
	local W, SKY = Config.Season.Wonder, Config.Season.Sky
	local function near(a: number, b: number, label: string)
		assert(math.abs(a - b) < 1e-4, ("%s: expected %s, got %s"):format(label, b, a))
	end

	-- 1. Pentatonic scale climbs strictly and doubles every octave.
	local notes, prev = W.PentatonicSemitones, 0
	for i = 1, #notes * 2 do
		local speed = WonderMath.pentatonicSpeed(i, notes, W.BellBaseSpeed)
		assert(speed > prev, "pentatonic note " .. i .. " ascends")
		prev = speed
	end
	near(
		WonderMath.pentatonicSpeed(#notes + 1, notes, W.BellBaseSpeed),
		W.BellBaseSpeed * 2,
		"octave x2"
	)

	-- 2. Orb Lissajous path stays within configured height and drift bounds.
	local lake = Config.Season.Scenes.Lake.Center
	local path = {
		center = lake,
		radius = W.OrbLakeRadius,
		freq = Vector3.new(0.23, 0.41, 0.31),
		phase = 1.2,
	}
	for step = 0, 40 do
		local p = WonderMath.orbPosition(path, W.OrbHeight, step * 0.7)
		assert(p.Y >= W.OrbHeight.Min - 1e-4 and p.Y <= W.OrbHeight.Max + 1e-4, "orb Y in range")
		assert(math.abs(p.X - lake.X) <= W.OrbLakeRadius.X + 1e-4, "orb X in range")
		assert(math.abs(p.Z - lake.Z) <= W.OrbLakeRadius.Y + 1e-4, "orb Z in range")
	end

	-- 3. Market tree center matches WinterScenes; ornaments stay inside 4..12 studs.
	local m = Config.Season.Scenes.Market
	local dir = Vector3.new(m.Center.X, 0, m.Center.Z).Unit
	local expected = (
		CFrame.new(m.Center)
		* CFrame.Angles(0, math.atan2(-dir.Z, dir.X), 0)
		* CFrame.new(0, 0, m.Length / 2 + W.MarketTreeOffset)
	).Position
	near(
		(WonderMath.marketTreeCenter(m.Center, m.Length, W.MarketTreeOffset) - expected).Magnitude,
		0,
		"tree pos"
	)
	for i = 1, W.OrnamentCount do
		local off = WonderMath.ornamentOffset(i, W, 1.25)
		assert(
			off.Y >= W.OrnamentHeight.Min - 1e-4 and off.Y <= W.OrnamentHeight.Max + 1e-4,
			"ornament Y"
		)
	end

	-- 4. Night check matches sky moods; parade runs only in night slots and ends after duration.
	local slot = SKY.HoldSeconds + SKY.BlendSeconds
	assert(
		not WonderMath.isNightMood(SKY, 10, W.ParadeNightStartHour, W.ParadeNightEndHour),
		"day is not night"
	)
	assert(
		WonderMath.isNightMood(SKY, 2 * slot + 10, W.ParadeNightStartHour, W.ParadeNightEndHour),
		"aurora is night"
	)
	local nightSlot: number?, daySlot: number? = nil, nil
	for k = 0, 20 do
		local t0 = k * W.ParadeIntervalSeconds
		if WonderMath.isNightMood(SKY, t0, W.ParadeNightStartHour, W.ParadeNightEndHour) then
			nightSlot = nightSlot or t0
		else
			daySlot = daySlot or t0
		end
	end
	assert(nightSlot ~= nil and daySlot ~= nil, "both night and day slots occur")
	local mid =
		WonderMath.paradeProgress((nightSlot :: number) + W.ParadeDurationSeconds * 0.5, W, SKY)
	assert(mid ~= nil, "night slot active mid-flight")
	near(mid :: number, 0.5, "mid-flight progress")
	assert(
		WonderMath.paradeProgress((nightSlot :: number) + W.ParadeDurationSeconds + 1, W, SKY)
			== nil,
		"ends"
	)
	assert(WonderMath.paradeProgress((daySlot :: number) + 5, W, SKY) == nil, "day slot silent")
	-- A slot that starts at night but lands in daylight never flies.
	for t = 0, 20 * W.ParadeIntervalSeconds, W.ParadeIntervalSeconds do
		local endsDay = not WonderMath.isNightMood(
			SKY,
			t + W.ParadeDurationSeconds,
			W.ParadeNightStartHour,
			W.ParadeNightEndHour
		)
		if endsDay then
			assert(WonderMath.paradeProgress(t + 1, W, SKY) == nil, "no parade into daylight")
		end
	end
	-- Ornament contact: inside the box is 0, outside is the gap.
	near(WonderMath.boxDistance(Vector3.new(0.5, 0, 0), Vector3.new(2, 2, 2)), 0, "inside box")
	near(WonderMath.boxDistance(Vector3.new(4, 0, 0), Vector3.new(2, 2, 2)), 3, "beside box")
	-- A body between two ornaments rings only one, and keeps it until contact ends.
	assert(WonderMath.pickOrnament({ 0.98, 0.97 }, nil, 1.1) == 2, "nearest of two in range")
	assert(WonderMath.pickOrnament({ 0.5, 0.2 }, 1, 1.1) == 1, "held ornament stays picked")
	assert(WonderMath.pickOrnament({ 2, 0.2 }, 1, 1.1) == 2, "moves on once held leaves range")
	assert(WonderMath.pickOrnament({ 2, 3 }, 1, 1.1) == nil, "nothing in range")

	-- 5. Sleigh arc starts at ParadeStart, peaks at +ParadeArcHeight, and lands at ParadeEnd.
	local p0, f0 = WonderMath.paradeArcPose(W.ParadeStart, W.ParadeEnd, W.ParadeArcHeight, 0)
	local pMid, fMid = WonderMath.paradeArcPose(W.ParadeStart, W.ParadeEnd, W.ParadeArcHeight, 0.5)
	local p1, f1 = WonderMath.paradeArcPose(W.ParadeStart, W.ParadeEnd, W.ParadeArcHeight, 1)
	near((p0 - W.ParadeStart).Magnitude, 0, "arc start")
	near((p1 - W.ParadeEnd).Magnitude, 0, "arc end")
	near(pMid.Y, W.ParadeStart.Y + W.ParadeArcHeight, "arc peak")
	assert(f0.Y > 0 and math.abs(fMid.Y) < 1e-4 and f1.Y < 0, "arc pitches up, level, down")
	print("WonderMath.spec: 5 passed")
end
