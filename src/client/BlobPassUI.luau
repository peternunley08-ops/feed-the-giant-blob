--!strict
-- Blob Pass season panel UI (issue #302): free play track + premium game-pass track.
-- Display and claim requests only; the server validates XP, ownership, rate limits and grants.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BlobPassMath = require(ReplicatedStorage.Shared.BlobPassMath)
local Config = require(ReplicatedStorage.Shared.Config)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

local PASS = Config.BlobPass
local PREMIUM_ID = PurchaseConfig.Passes.BlobPassPremium
local CARD_BG = Color3.fromHex("FFFDF7")
local PREM_BG = Color3.fromHex("FFF5D6")
local KIND_ICON: { [string]: string } = { Coins = "🪙", Snack = "🍬", Cosmetic = "🎩" }

local player = Players.LocalPlayer
local BlobPassUI = {}

local function makeText(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	maxPx: number,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Position, l.Size, l.ZIndex = 1, pos, size, 5
	l.Font, l.TextColor3, l.Text = UiStyle.Font, UiStyle.Ink, text
	l.TextScaled, l.TextWrapped = true, true
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize, c.MaxTextSize, c.Parent = 14, maxPx, l
	l.Parent = parent
	return l
end

local function makeCard(
	parent: Instance,
	name: string,
	order: number,
	height: number,
	bg: Color3
): Frame
	local box = Instance.new("Frame")
	box.Name, box.LayoutOrder, box.ZIndex = name, order, 4
	box.Size, box.BackgroundColor3 = UDim2.new(1, 0, 0, height), bg
	UiStyle.Round(box, UiStyle.InnerRadius())
	UiStyle.Outline(box)
	box.Parent = parent
	return box
end

local function rewardCaption(reward: BlobPassMath.Reward): string
	return `{KIND_ICON[reward.Kind] or "⭐"} {reward.Label}`
end

function BlobPassUI.Init()
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "BlobPassUI")
	local claimRemote = remotes and Startup.Wait(remotes, RemoteNames.ClaimBlobPass, "BlobPassUI")
	local panel = StoreUI.CreatePanel("BlobPass", "gold", "Pass")
	if not (panel and claimRemote and claimRemote:IsA("RemoteEvent")) then
		return
	end
	panel.Selectable = false
	local limit = panel:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = PASS.MaxSize
	end
	if not UserInputService.TouchEnabled then
		panel.Size = UDim2.new(0.94, 0, 0.8, -40)
	end
	local header = panel:FindFirstChild("Header")
	local title = header and header:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Text = `⭐ {PASS.SeasonName}`
	end

	-- Season summary card: real end countdown + XP tier progress bar.
	local summary = makeCard(panel, "Summary", 1, 96, CARD_BG)
	local endsLabel = makeText(summary, "", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 6), 15)
	local tierLabel = makeText(summary, "", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 28), 18)
	local track = Instance.new("Frame")
	track.Position, track.Size = UDim2.fromOffset(8, 54), UDim2.new(1, -16, 0, 14)
	track.BackgroundColor3, track.ZIndex = Color3.fromHex("D9D2E6"), 5
	UiStyle.Round(track)
	UiStyle.Outline(track)
	track.Parent = summary
	local fill = Instance.new("Frame")
	fill.Size, fill.ZIndex, fill.BackgroundColor3 =
		UDim2.fromScale(0, 1), 6, Color3.fromHex("52E58B")
	UiStyle.Round(fill)
	fill.Parent = track
	makeText(
		summary,
		`Feed (+{PASS.XpPerThrow} XP) & POP (+{PASS.XpPerPop} XP) to level up!`,
		UDim2.new(1, -16, 0, 20),
		UDim2.fromOffset(8, 72),
		14
	)

	-- Premium game-pass unlock bar (id = 0 keeps it disabled as "Coming Soon").
	local premBtn = StoreUI.AddButton(panel, "🔒 Premium Pass — Coming Soon!", "grey")
	premBtn.Name, premBtn.LayoutOrder, premBtn.ZIndex = "PremiumPass", 2, 4
	premBtn.Size = UDim2.new(1, 0, 0, 48)

	-- Feedback notice (e.g. Claimed! / Snack bag full!).
	local notice = Instance.new("TextLabel")
	notice.Name, notice.LayoutOrder, notice.ZIndex, notice.Visible = "Notice", 3, 5, false
	notice.Size = UDim2.new(1, 0, 0, 40)
	notice.Font, notice.TextColor3, notice.TextScaled, notice.TextWrapped =
		UiStyle.Font, UiStyle.Ink, true, true
	local nc = Instance.new("UITextSizeConstraint")
	nc.MinTextSize, nc.MaxTextSize, nc.Parent = 14, 17, notice
	UiStyle.Card(notice)
	notice.Parent = panel

	local noticeSeq = 0
	local function showNotice(msg: string)
		noticeSeq += 1
		local seq = noticeSeq
		notice.Text = msg
		notice.Visible = true
		local hold = if PopImpact.ReducedMotion() then 2.5 else 3
		task.delay(hold, function()
			if seq == noticeSeq then
				notice.Visible = false
			end
		end)
	end

	-- Column headers for Free vs Premium tracks.
	local colRow = Instance.new("Frame")
	colRow.BackgroundTransparency, colRow.LayoutOrder, colRow.Size = 1, 4, UDim2.new(1, 0, 0, 24)
	colRow.Parent = panel
	makeText(
		colRow,
		"FREE TRACK",
		UDim2.new(0.5, -4, 1, 0),
		UDim2.new(),
		15,
		Enum.TextXAlignment.Center
	)
	makeText(
		colRow,
		"👑 PREMIUM TRACK",
		UDim2.new(0.5, -4, 1, 0),
		UDim2.new(0.5, 4, 0, 0),
		15,
		Enum.TextXAlignment.Center
	)

	local lastClaimAt = -math.huge
	local function requestClaim(tier: number, trackName: BlobPassMath.Track)
		if os.clock() - lastClaimAt < 0.4 then
			return
		end
		lastClaimAt = os.clock()
		SoundFx.Play("Click")
		claimRemote:FireServer(tier, trackName)
	end

	local function promptPremium()
		if PREMIUM_ID <= 0 then
			return
		end
		SoundFx.Play("Click")
		MarketplaceService:PromptGamePassPurchase(player, PREMIUM_ID)
	end

	premBtn.Activated:Connect(function()
		if PREMIUM_ID > 0 and player:GetAttribute("BlobPassPremiumOwned") ~= true then
			promptPremium()
		end
	end)

	-- Build all 10 tier rows (two chunky side-by-side reward tiles per tier).
	type TierRow = { badge: TextLabel, freeBtn: TextButton, premBtn: TextButton }
	local rows: { TierRow } = {}
	local totalTiers = BlobPassMath.TierCount()
	for tier = 1, totalTiers do
		local entry = PASS.Tiers[tier]
		local isTop = tier == totalTiers
		local card =
			makeCard(panel, "Tier_" .. tier, 10 + tier, 114, if isTop then PREM_BG else CARD_BG)

		local badge = makeText(
			card,
			if isTop
				then `🏆 TIER {tier} — TOP PRIZE`
				else `Tier {tier} · {tier * PASS.XpPerTier} XP`,
			UDim2.new(1, -16, 0, 22),
			UDim2.fromOffset(8, 4),
			15
		)

		local function makeTile(
			xScale: number,
			xOff: number,
			bg: Color3,
			reward: BlobPassMath.Reward
		): TextButton
			local tile = Instance.new("Frame")
			tile.Position, tile.Size = UDim2.new(xScale, xOff, 0, 28), UDim2.new(0.5, -10, 0, 80)
			tile.BackgroundColor3, tile.ZIndex = bg, 5
			UiStyle.Round(tile, 10)
			UiStyle.Outline(tile)
			tile.Parent = card
			makeText(
				tile,
				rewardCaption(reward),
				UDim2.new(1, -10, 0, 26),
				UDim2.fromOffset(5, 4),
				14,
				Enum.TextXAlignment.Center
			).ZIndex =
				6
			local btn = Instance.new("TextButton")
			btn.Position, btn.Size = UDim2.new(0, 6, 1, -48), UDim2.new(1, -12, 0, 44)
			btn.Text, btn.ZIndex = "Locked", 6
			UiStyle.Candy(btn, "grey")
			btn.Parent = tile
			return btn
		end

		local freeBtn = makeTile(0, 6, CARD_BG, entry.Free :: any)
		local pBtn = makeTile(0.5, 4, PREM_BG, entry.Premium :: any)

		freeBtn.Activated:Connect(function()
			local xp = BlobPassMath.SanitizeXp(player:GetAttribute("BlobPassXp"))
			local fm = BlobPassMath.SanitizeMask(player:GetAttribute("BlobPassFreeMask"))
			if BlobPassMath.TierForXp(xp) >= tier and not BlobPassMath.IsClaimed(fm, tier) then
				requestClaim(tier, "Free")
			else
				SoundFx.Play("NoCoins")
			end
		end)
		pBtn.Activated:Connect(function()
			local owns = player:GetAttribute("BlobPassPremiumOwned") == true
			if not owns then
				if PREMIUM_ID > 0 then
					promptPremium()
				end
				return
			end
			local xp = BlobPassMath.SanitizeXp(player:GetAttribute("BlobPassXp"))
			local pm = BlobPassMath.SanitizeMask(player:GetAttribute("BlobPassPremiumMask"))
			if BlobPassMath.TierForXp(xp) >= tier and not BlobPassMath.IsClaimed(pm, tier) then
				requestClaim(tier, "Premium")
			else
				SoundFx.Play("NoCoins")
			end
		end)
		table.insert(rows, { badge = badge, freeBtn = freeBtn, premBtn = pBtn })
	end

	local function refresh()
		local xp = BlobPassMath.SanitizeXp(player:GetAttribute("BlobPassXp"))
		local freeMask = BlobPassMath.SanitizeMask(player:GetAttribute("BlobPassFreeMask"))
		local premMask = BlobPassMath.SanitizeMask(player:GetAttribute("BlobPassPremiumMask"))
		local ownsPremium = player:GetAttribute("BlobPassPremiumOwned") == true

		endsLabel.Text = BlobPassMath.EndsText(workspace:GetServerTimeNow())
		local tier, into, goal = BlobPassMath.TierProgress(xp)
		tierLabel.Text = if tier >= totalTiers
			then `MAX TIER! {tier}/{totalTiers}`
			else `Tier {tier}/{totalTiers}  ·  {into}/{goal} XP`
		fill.Size = UDim2.fromScale(math.clamp(into / math.max(goal, 1), 0, 1), 1)

		if ownsPremium then
			premBtn.Text, premBtn.Active, premBtn.Selectable =
				"👑 Premium Track Active!", false, false
			UiStyle.SetKind(premBtn, "gold")
		elseif PREMIUM_ID > 0 then
			premBtn.Text, premBtn.Active, premBtn.Selectable =
				"👑 Unlock Premium Track", true, true
			UiStyle.SetKind(premBtn, "gold")
		else
			premBtn.Text, premBtn.Active, premBtn.Selectable =
				"🔒 Premium Pass — Coming Soon!", false, false
			UiStyle.SetKind(premBtn, "grey")
		end

		for i, row in rows do
			local reached = tier >= i
			row.badge.TextColor3 = if reached then Color3.fromHex("1A8F4A") else UiStyle.Ink
			if BlobPassMath.IsClaimed(freeMask, i) then
				row.freeBtn.Text = "Claimed ✓"
				UiStyle.SetKind(row.freeBtn, "gold")
			elseif reached then
				row.freeBtn.Text = "Claim!"
				UiStyle.SetKind(row.freeBtn, "green")
			else
				row.freeBtn.Text = `Tier {i}`
				UiStyle.SetKind(row.freeBtn, "grey")
			end

			if BlobPassMath.IsClaimed(premMask, i) then
				row.premBtn.Text = "Claimed ✓"
				row.premBtn.Active, row.premBtn.Selectable = true, true
				UiStyle.SetKind(row.premBtn, "green")
			elseif not ownsPremium then
				row.premBtn.Text = if PREMIUM_ID > 0 then "Unlock" else "Coming Soon"
				row.premBtn.Active, row.premBtn.Selectable = PREMIUM_ID > 0, PREMIUM_ID > 0
				UiStyle.SetKind(row.premBtn, if PREMIUM_ID > 0 then "purple" else "grey")
			elseif reached then
				row.premBtn.Text = "Claim!"
				row.premBtn.Active, row.premBtn.Selectable = true, true
				UiStyle.SetKind(row.premBtn, "gold")
			else
				row.premBtn.Text = `Tier {i}`
				row.premBtn.Active, row.premBtn.Selectable = true, true
				UiStyle.SetKind(row.premBtn, "grey")
			end
		end
	end

	claimRemote.OnClientEvent:Connect(function(status: any)
		if status == "ok" then
			SoundFx.Play("TierFanfare")
			showNotice("Claimed! Enjoy your reward!")
		elseif status == "bag_full" then
			SoundFx.Play("NoCoins")
			showNotice("Snack bag full! Use a snack first.")
		else
			SoundFx.Play("NoCoins")
			showNotice("Could not claim right now. Try again soon!")
		end
	end)

	for _, attr in
		{ "BlobPassXp", "BlobPassFreeMask", "BlobPassPremiumMask", "BlobPassPremiumOwned" }
	do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end

	task.spawn(function()
		while panel.Parent do
			if panel.Visible then
				endsLabel.Text = BlobPassMath.EndsText(workspace:GetServerTimeNow())
			end
			task.wait(1)
		end
	end)
	refresh()
end

return table.freeze(BlobPassUI)
