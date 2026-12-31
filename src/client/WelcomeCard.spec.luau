--!strict
-- Studio command bar: require(game.StarterPlayer.StarterPlayerScripts.Client["WelcomeCard.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WelcomeCard = require(script.Parent.WelcomeCard)

-- Projected sphere fill share of ViewportFrame height for a diameter-1 sphere at `mult` heights
-- away with vertical `fovDeg`.
local function sphereFill(mult: number, fovDeg: number): number
	local halfFov = math.rad(fovDeg * 0.5)
	local halfSphere = math.asin(0.5 / mult)
	return math.tan(halfSphere) / math.tan(halfFov)
end

-- Pre-#322 baseline: MaxSize (440, 400), 182 px fixed vertical chrome, 1.9x distance, 40 deg FOV.
local function baselineBlobPx(safeH: number): number
	local cardH = math.min(400, math.floor(safeH * 0.92))
	local viewportH = math.max(0, cardH - 182)
	return viewportH * sphereFill(1.9, 40)
end

return function()
	local settings = Config.Welcome
	local fill = sphereFill(settings.CameraDistanceMultiplier, settings.CameraFov)

	local reel = require(script.Parent.WelcomeReel)
	local _, _, open = reel.Pose(53)
	local _, squash, shut, blink = reel.Pose(54)
	local _, stretch = reel.Pose(106)
	assert(open > 1 and shut < 1 and blink < 0.2, "Chomp on contact")
	assert(squash < 1 and stretch > 1, "Compress then launch")
	local _, start = reel.Pose(1)
	local _, finish = reel.Pose(240)
	assert(start == finish, "The loop must settle before restarting")

	for _, case in
		{
			{ label = "PC 1080p", w = 1920, h = 1024 },
			{ label = "PC 720p", w = 1280, h = 664 },
			{ label = "iPhone 14 landscape", w = 844, h = 334 },
			{ label = "iPhone SE landscape", w = 667, h = 315 },
			{ label = "Portrait phone", w = 360, h = 584 },
			{ label = "Narrow portrait phone", w = 320, h = 512 },
		}
	do
		local m = WelcomeCard.Layout(case.w, case.h)
		assert(
			m.cardWidth <= math.floor(case.w * settings.SafeScale)
				and m.cardHeight <= math.floor(case.h * settings.SafeScale),
			case.label .. ": Welcome card stays inside the safe area"
		)
		assert(
			m.buttonPx >= 44 and m.whatsNewWidthPx >= 44,
			case.label .. ": Play! and What's new keep >= 44 px touch targets"
		)
		local tilt =
			math.rad(math.abs(if m.compact then settings.CompactSheetTilt else settings.SheetTilt))
		local sheetWidth = m.cardWidth * math.cos(tilt) + m.cardHeight * math.sin(tilt)
		local sheetHeight = m.cardHeight * math.cos(tilt) + m.cardWidth * math.sin(tilt)
		assert(
			sheetWidth <= case.w and sheetHeight <= case.h,
			case.label .. ": Backing fits the safe area"
		)
		local blobPx = math.min(m.viewportWidth, m.viewportHeight) * fill
		local ratio = blobPx / baselineBlobPx(case.h)
		assert(
			ratio >= 1.5 and ratio <= 1.8,
			string.format("%s: hero blob scale %.2fx (expected ~1.6x)", case.label, ratio)
		)
	end
end
