--!strict
-- Daily Rewards panel (issue #296): 7-day streak row + 28-day exclusive blob goal underneath.
-- Display only: server owns DailyStreak, DailyLoginCount, DailyGoalClaimed and rewards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyMath = require(ReplicatedStorage.Shared.DailyMath)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local NewYearMath = require(ReplicatedStorage.Shared.NewYearMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Schedule = require(ReplicatedStorage.Shared.Schedule)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)
local Startup = require(script.Parent.Startup)
local StoreUI = require(script.Parent.StoreUI)
local UiStyle = require(script.Parent.UiStyle)

type DayTile = {
	card: Frame,
	scale: UIScale,
	grad: UIGradient,
	dayLabel: TextLabel,
	rewardLabel: TextLabel,
}

local player = Players.LocalPlayer
local DailyRewardsUI = {}
local SUB_INK = Color3.fromRGB(88, 70, 122)
local BAR_BG = Color3.fromRGB(54, 39, 86)
local GOAL_TINT = Color3.fromRGB(255, 244, 206)

local function numberAttr(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" and value == value then math.floor(value) else 0
end

local function shortCoins(amount: number): string
	if amount >= 10000 then
		return string.format("%dK", math.floor(amount / 1000))
	elseif amount >= 1000 then
		local k = amount / 1000
		if k % 1 == 0 then
			return string.format("%dK", k)
		end
		return string.format("%.1fK", k)
	end
	return tostring(amount)
end

local function popBounce(scale: UIScale)
	if PopImpact.ReducedMotion() then
		return
	end
	scale.Scale = 1.07
	TweenService:Create(
		scale,
		TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

local function makeDayTile(parent: Instance, dayIndex: number, totalDays: number): DayTile
	local card = Instance.new("Frame")
	card.Name = "Day" .. dayIndex
	card.LayoutOrder = dayIndex
	card.Size = UDim2.new(1 / totalDays, -4, 1, 0)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.ZIndex = 4
	UiStyle.Round(card, 12)
	UiStyle.Outline(card).Thickness = 2
	local grad = UiStyle.Gradient(card, "grey")
	card.Parent = parent

	local scale = Instance.new("UIScale")
	scale.Parent = card

	local dayLabel = Instance.new("TextLabel")
	dayLabel.Position = UDim2.fromOffset(2, 4)
	dayLabel.Size = UDim2.new(1, -4, 0, 22)
	dayLabel.BackgroundTransparency = 1
	dayLabel.Font = UiStyle.Font
	dayLabel.TextScaled = true
	dayLabel.TextColor3 = UiStyle.Ink
	dayLabel.Text = "D" .. dayIndex
	dayLabel.ZIndex = 5
	local dayLimit = Instance.new("UITextSizeConstraint")
	dayLimit.MinTextSize = 14
	dayLimit.MaxTextSize = 16
	dayLimit.Parent = dayLabel
	dayLabel.Parent = card

	local rewardLabel = Instance.new("TextLabel")
	rewardLabel.Position = UDim2.fromOffset(2, 28)
	rewardLabel.Size = UDim2.new(1, -4, 1, -32)
	rewardLabel.BackgroundTransparency = 1
	rewardLabel.Font = Enum.Font.GothamBold
	rewardLabel.TextScaled = true
	rewardLabel.TextWrapped = true
	rewardLabel.TextColor3 = UiStyle.Ink
	rewardLabel.Text = ""
	rewardLabel.ZIndex = 5
	local rewardLimit = Instance.new("UITextSizeConstraint")
	rewardLimit.MinTextSize = 14
	rewardLimit.MaxTextSize = 15
	rewardLimit.Parent = rewardLabel
	rewardLabel.Parent = card

	return {
		card = card,
		scale = scale,
		grad = grad,
		dayLabel = dayLabel,
		rewardLabel = rewardLabel,
	}
end

function DailyRewardsUI.Init()
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "DailyRewardsUI")
	local claim = remotes and Startup.Wait(remotes, RemoteNames.ClaimDaily, "DailyRewardsUI")
	if not claim or not claim:IsA("RemoteEvent") then
		return
	end
	local panel, toggle = StoreUI.CreatePanel("DailyButton", "gold", "Daily")
	if not panel or not toggle then
		return
	end
	panel.Selectable = false
	local limit = panel:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(440, 410)
	end
	if not UserInputService.TouchEnabled then
		panel.Position = UDim2.new(0.5, 0, 0, 60)
		panel.Size = UDim2.new(0.92, 0, 0.78, -60)
	end
	local header = panel:FindFirstChild("Header")
	local headerTitle = header and header:FindFirstChild("Title")
	if headerTitle and headerTitle:IsA("TextLabel") then
		headerTitle.Text = "Daily Rewards"
	end

	-- 7-day streak row.
	local totalDays = #Config.DailyRewards
	local dayRow = Instance.new("Frame")
	dayRow.Name = "DayRow"
	dayRow.Size = UDim2.new(1, 0, 0, 76)
	dayRow.BackgroundTransparency = 1
	dayRow.LayoutOrder = 1
	dayRow.ZIndex = 4
	dayRow.Parent = panel

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Padding = UDim.new(0, 4)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = dayRow

	local tiles: { DayTile } = {}
	for dayIndex = 1, totalDays do
		tiles[dayIndex] = makeDayTile(dayRow, dayIndex, totalDays)
	end

	-- Main claim button (or real countdown when already claimed today).
	local claimButton = StoreUI.AddButton(panel, "Claim Daily Reward!", "green")
	claimButton.Name = "ClaimDailyButton"
	claimButton.Size = UDim2.new(1, 0, 0, 48)
	claimButton.LayoutOrder = 2
	claimButton.ZIndex = 4

	local saverLine = Instance.new("TextLabel")
	saverLine.Name = "SaverLine"
	saverLine.Size = UDim2.new(1, 0, 0, 22)
	saverLine.BackgroundTransparency = 1
	saverLine.Font = Enum.Font.GothamBold
	saverLine.TextSize = 14
	saverLine.TextColor3 = SUB_INK
	saverLine.Text = ""
	saverLine.LayoutOrder = 3
	saverLine.ZIndex = 4
	saverLine.Visible = false
	saverLine.Parent = panel

	-- 28-day long-term goal card under the day row (Adopt Me Star Rewards layout idea).
	local goalCard = Instance.new("Frame")
	goalCard.Name = "DailyGoalCard"
	goalCard.Size = UDim2.new(1, 0, 0, 114)
	goalCard.LayoutOrder = 4
	goalCard.ZIndex = 4
	UiStyle.Card(goalCard)
	goalCard.BackgroundColor3 = GOAL_TINT
	goalCard.Parent = panel
	local goalScale = Instance.new("UIScale")
	goalScale.Parent = goalCard

	local goalHeader = Instance.new("TextLabel")
	goalHeader.Name = "GoalTitle"
	goalHeader.Position = UDim2.fromOffset(12, 8)
	goalHeader.Size = UDim2.new(1, -24, 0, 24)
	goalHeader.BackgroundTransparency = 1
	goalHeader.Font = UiStyle.Font
	goalHeader.TextSize = 18
	goalHeader.TextColor3 = UiStyle.Ink
	goalHeader.TextXAlignment = Enum.TextXAlignment.Left
	goalHeader.TextTruncate = Enum.TextTruncate.AtEnd
	goalHeader.Text = "⭐ YOUR GOAL: " .. Config.DailyGoal.BabyId
	goalHeader.ZIndex = 5
	goalHeader.Parent = goalCard

	local goalSub = Instance.new("TextLabel")
	goalSub.Name = "GoalSub"
	goalSub.Position = UDim2.fromOffset(12, 32)
	goalSub.Size = UDim2.new(1, -24, 0, 18)
	goalSub.BackgroundTransparency = 1
	goalSub.Font = Enum.Font.GothamBold
	goalSub.TextSize = 14
	goalSub.TextColor3 = SUB_INK
	goalSub.TextXAlignment = Enum.TextXAlignment.Left
	goalSub.Text = "Exclusive " .. Config.DailyGoal.Rarity .. " Blob Baby"
	goalSub.ZIndex = 5
	goalSub.Parent = goalCard

	local barTrack = Instance.new("Frame")
	barTrack.Name = "GoalBar"
	barTrack.Position = UDim2.fromOffset(12, 54)
	barTrack.Size = UDim2.new(1, -24, 0, 24)
	barTrack.BackgroundColor3 = BAR_BG
	barTrack.ClipsDescendants = true
	barTrack.ZIndex = 5
	UiStyle.Round(barTrack)
	UiStyle.Outline(barTrack).Thickness = 2
	barTrack.Parent = goalCard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.ZIndex = 6
	UiStyle.Round(barFill)
	local barGrad = UiStyle.Gradient(barFill, "gold")
	barFill.Parent = barTrack

	local barText = Instance.new("TextLabel")
	barText.Size = UDim2.fromScale(1, 1)
	barText.BackgroundTransparency = 1
	barText.Font = UiStyle.Font
	barText.TextSize = 15
	barText.TextColor3 = Color3.new(1, 1, 1)
	barText.TextStrokeColor3 = UiStyle.Ink
	barText.TextStrokeTransparency = 0
	barText.Text = "0 / " .. Config.DailyGoal.Days
	barText.ZIndex = 7
	barText.Parent = barTrack

	local goalPrompt = Instance.new("TextLabel")
	goalPrompt.Name = "GoalPrompt"
	goalPrompt.Position = UDim2.fromOffset(12, 84)
	goalPrompt.Size = UDim2.new(1, -24, 0, 22)
	goalPrompt.BackgroundTransparency = 1
	goalPrompt.Font = Enum.Font.GothamBold
	goalPrompt.TextSize = 14
	goalPrompt.TextColor3 = UiStyle.Ink
	goalPrompt.TextXAlignment = Enum.TextXAlignment.Left
	goalPrompt.TextTruncate = Enum.TextTruncate.AtEnd
	goalPrompt.ZIndex = 5
	goalPrompt.Parent = goalCard

	local lastClaimAt = -math.huge
	claimButton.Activated:Connect(function()
		if player:GetAttribute("DailyReady") ~= true or os.clock() - lastClaimAt < 0.5 then
			return
		end
		lastClaimAt = os.clock()
		claim:FireServer()
	end)

	local function paintTileText(tile: DayTile, brightBg: boolean)
		local color = if brightBg then Color3.new(1, 1, 1) else UiStyle.Ink
		local stroke = if brightBg then 0 else 1
		tile.dayLabel.TextColor3 = color
		tile.dayLabel.TextStrokeColor3 = UiStyle.Ink
		tile.dayLabel.TextStrokeTransparency = stroke
		tile.rewardLabel.TextColor3 = color
		tile.rewardLabel.TextStrokeColor3 = UiStyle.Ink
		tile.rewardLabel.TextStrokeTransparency = stroke
	end

	local function refreshCountdown()
		if player:GetAttribute("DailyReady") == true then
			return
		end
		local nextAt = numberAttr("DailyNextAt")
		local left = if nextAt > 0 then nextAt - workspace:GetServerTimeNow() else 0
		local formatted = Schedule.FormatCountdown(left)
		claimButton.Text = if formatted
			then "Next reward in " .. formatted
			else "Come back tomorrow!"
	end

	local function refresh()
		local tutorialDone = player:GetAttribute("TutorialDone") == true
		local ready = player:GetAttribute("DailyReady") == true
		local streak = math.clamp(numberAttr("DailyStreak"), 0, totalDays)
		local nextDay = streak % totalDays + 1
		local tier = math.max(1, numberAttr("Tier"))
		local mult = NewYearMath.GiftMultiplier(workspace:GetServerTimeNow())

		toggle.Visible = tutorialDone
		toggle:SetAttribute("NeedsAttention", ready)
		if panel.Visible then
			toggle.Text = "Close"
			UiStyle.SetKind(toggle, "gold")
		else
			toggle.Text = if ready then "Daily!" else "Daily"
			UiStyle.SetKind(toggle, if ready then "gold" else "purple")
		end

		local completedInCycle = if ready and streak == totalDays then 0 else streak
		for dayIndex, tile in tiles do
			local reward = DailyMath.ScaledReward(Config.DailyRewards[dayIndex], tier) * mult
			local isClaimed = dayIndex <= completedInCycle
			local isToday = ready and dayIndex == nextDay
			local suffix = if dayIndex == totalDays then "\n🎩" else ""
			if isClaimed then
				UiStyle.SetGradient(tile.grad, "green")
				paintTileText(tile, true)
				tile.rewardLabel.Text = "✓"
			elseif isToday then
				UiStyle.SetGradient(tile.grad, "gold")
				paintTileText(tile, false)
				tile.rewardLabel.Text = shortCoins(reward) .. suffix
			else
				UiStyle.SetGradient(tile.grad, "grey")
				paintTileText(tile, false)
				tile.rewardLabel.Text = shortCoins(reward) .. suffix
			end
		end

		if ready then
			local nextReward = numberAttr("DailyNextReward")
			if nextReward <= 0 then
				nextReward = DailyMath.ScaledReward(Config.DailyRewards[nextDay], tier) * mult
			end
			claimButton.Text =
				string.format("Claim Day %d  (+%s Coins!)", nextDay, MegaPopMath.Commas(nextReward))
			UiStyle.SetKind(claimButton, "green")
		else
			UiStyle.SetKind(claimButton, "grey")
			refreshCountdown()
		end

		local savers = numberAttr("StreakSavers")
		saverLine.Visible = savers > 0
		if savers > 0 then
			saverLine.Text = string.format("🛡️ Streak Savers ready: %d", savers)
		end

		local logins = numberAttr("DailyLoginCount")
		local goalClaimed = player:GetAttribute("DailyGoalClaimed") == true
		local clamped, goalDays = DailyMath.GoalProgress(logins)
		local ratio = math.clamp(clamped / goalDays, 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
		barFill.Visible = ratio > 0
		UiStyle.SetGradient(barGrad, if goalClaimed then "popFill" else "gold")
		barText.Text = string.format("%d / %d", clamped, goalDays)
		goalPrompt.Text = DailyMath.GoalPromptText(logins, goalClaimed, Config.DailyGoal.BabyId)
	end

	local lastClaimedId = numberAttr("DailyClaimedId")
	player:GetAttributeChangedSignal("DailyClaimedId"):Connect(function()
		local claimedId = numberAttr("DailyClaimedId")
		if claimedId <= lastClaimedId then
			return
		end
		lastClaimedId = claimedId
		refresh()
		if player:GetAttribute("DailyLastUnlockedGoal") == true then
			SoundFx.Play("TierFanfare")
		end
		if panel.Visible then
			local day = numberAttr("DailyLastClaimedDay")
			if tiles[day] then
				popBounce(tiles[day].scale)
			end
			popBounce(goalScale)
		end
	end)

	for _, attr in
		{
			"TutorialDone",
			"DailyReady",
			"DailyStreak",
			"DailyNextReward",
			"DailyNextAt",
			"StreakSavers",
			"DailyLoginCount",
			"DailyGoalClaimed",
			"Tier",
		}
	do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(refresh)
	refresh()

	task.spawn(function()
		while panel.Parent do
			if panel.Visible then
				refreshCountdown()
			end
			task.wait(1)
		end
	end)
end

return table.freeze(DailyRewardsUI)
