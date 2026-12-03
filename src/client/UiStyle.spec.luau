--!strict
-- Studio command bar: require(game.StarterPlayer.StarterPlayerScripts.Client["UiStyle.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UiStyle = require(script.Parent.UiStyle)

type Rect = UiStyle.PanelRect

local function overlaps(a: Rect, b: Rect): boolean
	return a.left < b.left + b.width
		and b.left < a.left + a.width
		and a.top < b.top + b.height
		and b.top < a.top + a.height
end

local function assertHudClear(
	w: number,
	h: number,
	touch: boolean,
	controlsW: number?,
	controlsH: number?
)
	local label = string.format("%dx%d", w, h)
	local dock = UiStyle.DockLayout(w, h, touch)
	local hud = UiStyle.RightHudLayout(w, h)
	local rs = UiStyle.RightStackLayout(w, h)
	local stack =
		{ left = w - rs.edge - rs.width, top = rs.top, width = rs.width, height = rs.height }
	local rects: { { name: string, rect: Rect } } = {
		{ name = "Coins", rect = hud.coins },
		{ name = "POP", rect = hud.pop },
		{ name = "Task tracker", rect = hud.tracker },
		{ name = "Next world", rect = hud.nextWorld },
		{ name = "Right stack (all utilities visible)", rect = stack },
		{
			name = "Dock",
			rect = { left = dock.left, top = dock.top, width = dock.width, height = dock.height },
		},
	}
	if controlsW and controlsH then
		table.insert(rects, {
			name = "THROW/Jump",
			rect = {
				left = w - controlsW,
				top = h - controlsH,
				width = controlsW,
				height = controlsH,
			},
		})
	else
		local chatH = Config.Ui.DockPcChatClearPx
		table.insert(rects, {
			name = "PC chat",
			rect = { left = 0, top = h - chatH, width = w * 0.5, height = chatH },
		})
	end
	for i, a in rects do
		assert(
			a.rect.left >= 0
				and a.rect.top >= 0
				and a.rect.left + a.rect.width <= w
				and a.rect.top + a.rect.height <= h,
			label .. ": " .. a.name .. " stays inside the viewport"
		)
		for j = 1, i - 1 do
			local b = rects[j]
			assert(not overlaps(a.rect, b.rect), label .. ": " .. a.name .. " clears " .. b.name)
		end
	end
	assert(
		hud.pop.height >= 44 and hud.tracker.height >= 44 and rs.boostsHeight >= 44,
		label .. ": touch targets"
	)
	assert(rs.gap > 0 and rs.inviteHeight >= Config.Ui.CloseButtonPx, label .. ": utility spacing")

	local banners = UiStyle.TopBannerLayout(w, h, touch)
	banners.height = math.min(banners.height, Config.Tutorial.HintHeightPx)
	for _, item in rects do
		assert(
			not overlaps(banners, item.rect),
			label .. ": first goal banner clears " .. item.name
		)
	end
end

local function assertDropOddsClear(w: number, h: number, touch: boolean)
	local dock = UiStyle.DockLayout(w, h, touch)
	local rs = UiStyle.RightStackLayout(w, h)
	local stack =
		{ left = w - rs.edge - rs.width, top = rs.top, width = rs.width, height = rs.height }
	local panel = UiStyle.DropOddsPanelLayout(w, h, touch, stack.top + stack.height)
	local dockRect = { left = dock.left, top = dock.top, width = dock.width, height = dock.height }
	assert(not overlaps(panel, dockRect), "Drop odds panel clears the dock")
	assert(not overlaps(panel, stack), "Drop odds panel clears the utilities")
	if touch then
		local controls = { left = w - 190, top = h - 124, width = 190, height = 124 }
		assert(
			not overlaps(panel, controls),
			string.format("%dx%d: Drop odds clear THROW/Jump", w, h)
		)
	end
	assert(
		panel.left >= 0
			and panel.width > 0
			and panel.left + panel.width <= w
			and panel.top >= 0
			and panel.top + panel.height <= h,
		"Drop odds panel is on screen"
	)
end

return function()
	local store = Config.Ui.Dock.Store
	assert(
		store.Order == 4 and store.Icon == "🛒" and not store.More,
		"Store is the fourth primary tile"
	)

	local primaryCount = 0
	local moreOrders: { [number]: boolean } = {}
	local moreCount = 0
	for _, slot in Config.Ui.Dock do
		if (slot :: { More: boolean? }).More then
			assert(not moreOrders[slot.Order], "More orders are unique")
			moreOrders[slot.Order] = true
			moreCount += 1
		else
			primaryCount += 1
		end
	end
	assert(primaryCount == 4, "The main dock has four primary buttons")
	for order = 1, moreCount do
		assert(moreOrders[order], "More orders are contiguous")
	end

	for _, case in
		{
			{ w = 844, h = 354, touch = true, cols = 3, bottom = 150 },
			{ w = 667, h = 339, touch = true, cols = 3, bottom = 150 },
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
		if case.touch and case.cols == 1 then
			assert(dock.clearLeft <= 80, label .. ": Portrait dock leaves the center clear")
		end
	end

	-- Conservative bounds for Roblox's small and large touch controls.
	assertHudClear(844, 390, true, 190, 124)
	assertHudClear(667, 375, true, 190, 124)
	assertHudClear(844, 354, true, 190, 124)
	assertHudClear(667, 339, true, 190, 124)
	assertHudClear(667, 315, true, 190, 124)

	local banner = UiStyle.TopBannerLayout(667, 315, true)
	local utilities = UiStyle.RightStackLayout(667, 315)
	local tutorialHeight = 68 + 4 + Config.Tutorial.HintHeightPx
	assert(
		utilities.beside and tutorialHeight > banner.height,
		"Hint and goal overflow the banner cap"
	)
	assert(
		banner.height > 0 and banner.top + banner.height == utilities.top - 8,
		"Banner cap clears the utilities by 8 px"
	)
	assertHudClear(390, 844, true, 190, 124)
	assertHudClear(1024, 768, true, 286, 180)
	assertHudClear(1280, 720, false)
	assertHudClear(900, 500, false)
	assertHudClear(1920, 1080, false)

	-- Wide screens: coins + POP share one top row; the quest sits top-right with Next world under it.
	local wide = UiStyle.RightHudLayout(1280, 720)
	for _, topbarH in { 44, 48, 52, 58 } do
		local bar = UiStyle.TopbarHudLayout(586, topbarH)
		local right = 0
		assert(
			bar.coins and bar.pop and bar.tracker and bar.nextWorld and bar.feedback,
			"All topbar controls fit"
		)
		local sharedH = bar.coins.height
		local sharedTop = bar.coins.top
		for _, rect in { bar.coins, bar.pop, bar.tracker, bar.nextWorld, bar.feedback } do
			assert(
				rect.left > right
					and rect.top == sharedTop
					and rect.height == sharedH
					and rect.top >= 0
					and rect.top + rect.height <= topbarH,
				"Topbar controls share one aligned row height inside " .. topbarH .. " px"
			)
			right = rect.left + rect.width
		end
		assert(
			bar.feedback.width == bar.feedback.height,
			"Topbar feedback button is a circle matching Roblox menu buttons"
		)
		assert(right < 586, "All five controls fit beside Roblox's buttons")
	end
	local narrowBar = UiStyle.TopbarHudLayout(260, 58)
	assert(
		narrowBar.coins and narrowBar.pop and not narrowBar.tracker and not narrowBar.nextWorld,
		"Narrow topbars keep the most relevant controls"
	)
	assert(not narrowBar.feedback, "Feedback falls back to More in a narrow topbar")
	assert(
		not UiStyle.TopbarHudLayout(350, 58).feedback,
		"Keep Feedback in More until the full row fits"
	)
	assert(
		next(UiStyle.TopbarHudLayout(200, 58)) == nil,
		"Keep the normal HUD when Core UI fills the row"
	)
	assert(
		UiStyle.TopBannerLayout(844, 334, true, true).top == Config.Ui.BannerTopPx,
		"Banners tuck cleanly under the topbar once Coins and POP move into it"
	)
	assert(
		wide.coins.top < wide.pop.top + wide.pop.height
			and wide.pop.top < wide.coins.top + wide.coins.height,
		"coins and POP share a row"
	)
	assert(
		wide.tracker.top == Config.Ui.HudTopPx and wide.nextWorld.top > wide.tracker.top,
		"quest top-right, Next world under it"
	)

	assertDropOddsClear(1920, 1024, false)
	assertDropOddsClear(1280, 664, false)
	assertDropOddsClear(844, 354, true)
	assertDropOddsClear(667, 339, true)
	assertDropOddsClear(844, 334, true)
	assertDropOddsClear(667, 315, true)
	assertDropOddsClear(360, 584, true)
	assertDropOddsClear(320, 512, true)
end
