--!strict
-- Studio command bar: require(game.StarterPlayer.StarterPlayerScripts.Client["UiStyle.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UiStyle = require(script.Parent.UiStyle)

local function assertDropOddsClear(w: number, h: number, touch: boolean, label: string)
	local dock = UiStyle.DockLayout(w, h, touch)
	local rs = UiStyle.RightStackLayout(w, h)
	local rightBottom = rs.top
		+ rs.boostsHeight
		+ rs.gap
		+ rs.friendHeight
		+ rs.gap
		+ rs.inviteHeight
		+ rs.gap
		+ Config.Ui.DropOddsToggleHeightPx
	local panel = UiStyle.DropOddsPanelLayout(w, h, touch, rightBottom, rs.width)
	local rightLeft = w - rs.edge - rs.width

	assert(panel.left >= dock.clearLeft, label .. ": Drop odds panel clears left dock (Babies)")
	assert(
		panel.top >= Config.Ui.RightStackTopNarrowPx,
		label .. ": Drop odds panel clears top bar"
	)
	assert(panel.top + panel.height <= h, label .. ": Drop odds panel stays inside viewport")
	local clearLeftOfStack = panel.left + panel.width <= rightLeft
	local clearBelowStack = panel.top >= rightBottom
	assert(clearLeftOfStack or clearBelowStack, label .. ": Drop odds panel clears top-right stack")
end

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

	-- PC 1920x1080 and 1280x720: single left column above bottom-left chat.
	local pc1080 = UiStyle.DockLayout(1920, 1024, false)
	local pc720 = UiStyle.DockLayout(1280, 664, false)
	assert(pc1080.cols == 1 and pc720.cols == 1, "PC uses a single left column")
	assert(
		pc720.top + pc720.height <= 664 - Config.Ui.DockPcChatClearPx
			and pc1080.top + pc1080.height <= 1024 - Config.Ui.DockPcChatClearPx,
		"PC dock stays clear above bottom-left chat"
	)

	-- Short PC window (small Studio / windowed): wraps 2x2 and stays on screen.
	local pcShort = UiStyle.DockLayout(740, 204, false)
	assert(pcShort.cols == 2, "short PC window uses a 2x2 dock")
	assert(pcShort.top >= 0 and pcShort.top + pcShort.height <= 204, "short PC dock fits on screen")

	-- Phone right-stack: FriendChip stacks cleanly above InviteToast with zero overlap,
	-- and Boosts + Friend + Invite clear the landscape phone THROW button (Y >= 191).
	for _, size in { { 844, 334 }, { 667, 315 } } do
		local rs = UiStyle.RightStackLayout(size[1], size[2])
		assert(rs.gap > 0, "RightStack keeps a positive gap between FriendChip and InviteToast")
		local inviteBottom = rs.top
			+ rs.boostsHeight
			+ rs.gap
			+ rs.friendHeight
			+ rs.gap
			+ rs.inviteHeight
		assert(
			inviteBottom <= 190,
			string.format(
				"Phone %dx%d right stack clears THROW (%d)",
				size[1],
				size[2],
				inviteBottom
			)
		)
	end

	-- Open Drop odds panel never overlaps Babies/left dock or the right stack across viewports.
	assertDropOddsClear(1920, 1024, false, "PC 1080p")
	assertDropOddsClear(1280, 664, false, "PC 720p")
	assertDropOddsClear(844, 334, true, "iPhone 14 landscape")
	assertDropOddsClear(667, 315, true, "iPhone SE landscape")
	assertDropOddsClear(360, 584, true, "Portrait phone")
	assertDropOddsClear(320, 512, true, "Narrow portrait phone")
end
