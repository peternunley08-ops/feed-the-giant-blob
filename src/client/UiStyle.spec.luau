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
	local store = Config.Ui.Dock.Store
	assert(
		store.Order == 4 and store.Icon == "🪙" and not store.More,
		"Store is the fourth primary tile"
	)

	local primaryCount = 0
	local moreOrders: { [number]: boolean } = {}
	for _, slot in Config.Ui.Dock do
		if (slot :: { More: boolean? }).More then
			assert(not moreOrders[slot.Order], "More orders are unique")
			moreOrders[slot.Order] = true
		else
			primaryCount += 1
		end
	end
	assert(primaryCount == 4, "The main dock has four primary buttons")
	for order = 1, 13 do
		assert(moreOrders[order], "More orders are contiguous")
	end

	for _, case in
		{
			{ w = 844, h = 334, touch = true, cols = 3, bottom = 150 },
			{ w = 667, h = 315, touch = true, cols = 3, bottom = 150 },
			{ w = 360, h = 584, touch = true, cols = 1, bottom = 300 },
			{ w = 320, h = 512, touch = true, cols = 1, bottom = 300 },
			{ w = 1920, h = 1024, touch = false, cols = 1 },
			{ w = 1280, h = 664, touch = false, cols = 1 },
			{ w = 900, h = 500, touch = false, cols = 3 },
			{ w = 740, h = 204, touch = false, cols = 3, bottom = 204 },
		}
	do
		local label = string.format("%dx%d", case.w, case.h)
		local dock = UiStyle.DockLayout(case.w, case.h, case.touch)
		local rows = if case.cols == 1 then 5 else 2 -- 2x2 primary block, plus More beside it
		assert(dock.cols == case.cols and dock.rows == rows, label .. ": Fits four tiles and More")
		assert(dock.cell >= 44, label .. ": Buttons are at least 44 px")
		local bottom = case.bottom or case.h - Config.Ui.DockPcChatClearPx
		assert(
			dock.top >= 0 and dock.top + dock.height <= bottom,
			label .. ": Dock clears chat or thumbstick"
		)
		local barLeft = (case.w - math.min(Config.Ui.TopBarMaxWidthPx, case.w * 0.92)) * 0.5
		assert(
			dock.top >= Config.Ui.DockTopNarrowPx or dock.left + dock.width <= barLeft,
			label .. ": Dock clears the centered Coin + POP bar"
		)
		if case.touch and case.cols == 1 then
			assert(dock.clearLeft <= 80, label .. ": Portrait dock leaves the center clear")
		end
	end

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
