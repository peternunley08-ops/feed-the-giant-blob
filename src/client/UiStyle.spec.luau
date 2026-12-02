--!strict
-- Studio command bar: require(game.StarterPlayer.StarterPlayerScripts.Client["UiStyle.spec"])()

local UiStyle = require(script.Parent.UiStyle)

return function()
	-- iPhone 14 landscape (844 x 334 safe height): wraps 2x2 above the thumbstick (Y <= 150)
	-- and stays >= 44 px per button.
	local phoneLandscape = UiStyle.DockLayout(844, 334, true)
	assert(phoneLandscape.cols == 2, "Landscape phone uses a 2x2 compact grid")
	assert(phoneLandscape.cell >= 44, "Phone touch target stays >= 44 px")
	assert(
		phoneLandscape.top + phoneLandscape.height <= 150,
		"Landscape phone dock clears the bottom-left thumbstick"
	)
	assert(
		phoneLandscape.left + phoneLandscape.width < (844 - 400) * 0.5,
		"Landscape phone dock clears the centered Coin + POP bar"
	)

	-- Narrow portrait phone (360 x 584 safe height): 1x4 column below the top bar (Y >= 48),
	-- narrow enough to leave the center play area open.
	local phonePortrait = UiStyle.DockLayout(360, 584, true)
	assert(phonePortrait.cols == 1, "Portrait phone uses a single left column")
	assert(phonePortrait.top >= 48, "Portrait phone dock sits below the Coin + POP bar")
	assert(phonePortrait.clearLeft <= 80, "Portrait phone dock keeps the center clear")
	assert(
		phonePortrait.top + phonePortrait.height <= 300,
		"Portrait phone dock clears the bottom-left thumbstick"
	)

	-- PC 1920x1080 and 1280x720: single left column below native top-left chat.
	local pc1080 = UiStyle.DockLayout(1920, 1024, false)
	local pc720 = UiStyle.DockLayout(1280, 664, false)
	assert(pc1080.cols == 1 and pc720.cols == 1, "PC uses a single left column")
	assert(pc720.top >= 220 and pc1080.top >= 220, "PC dock stays clear of top-left chat")

	-- Short PC window (small Studio / windowed): the whole dock stays on screen.
	local pcShort = UiStyle.DockLayout(740, 204, false)
	assert(pcShort.cols == 2, "short PC window uses a 2x2 dock")
	assert(pcShort.top >= 0 and pcShort.top + pcShort.height <= 204, "short PC dock fits on screen")
end
