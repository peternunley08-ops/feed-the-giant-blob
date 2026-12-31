--!strict
-- Studio command bar during Play: require(game.Players.LocalPlayer.PlayerScripts.Client["Tutorial.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Tutorial = require(script.Parent.Tutorial)

return function()
	local width = Config.Tutorial.BubbleMaxWidthPx
	assert(Tutorial.BubbleInset(width + 10) == 0, "Wide button keeps a centered hint")
	assert(Tutorial.BubbleInset(width - 80) == 40, "Narrow button and card share a left edge")

	-- Step progression starts directly at Feed (food is already equipped) and switches to Pop when full.
	assert(
		Tutorial.Step(0, 20) == "Feed",
		"New player starts directly on Feed, not a fake apple pile"
	)
	assert(Tutorial.Step(5, 20) == "Feed", "Partial fill stays on Feed")
	assert(Tutorial.Step(20, 20) == "Pop", "Full blob switches to Pop")
	assert(Tutorial.Step(25, 20) == "Pop", "Overfull blob stays on Pop")

	-- Input-aware Feed wording drops "grab food" and warns when out of range.
	assert(
		Tutorial.FeedText(false, Enum.PreferredInput.Touch) == "Walk closer to your blob!",
		"Out-of-range feed tells player to walk closer"
	)
	assert(
		Tutorial.FeedText(true, Enum.PreferredInput.Touch) == "Tap THROW at your blob!",
		"Touch feed wording names THROW"
	)
	assert(
		Tutorial.FeedText(true, Enum.PreferredInput.KeyboardAndMouse) == "Click your blob!",
		"Mouse feed wording is short and clear"
	)
	assert(
		Tutorial.FeedText(true, Enum.PreferredInput.Gamepad) == "Press RT!",
		"Gamepad feed wording names RT"
	)

	-- Pop wording matches range and input.
	assert(
		Tutorial.PopText(true, Enum.PreferredInput.Touch) == "FULL! Tap POP!",
		"Touch in-range pop wording"
	)
	assert(
		Tutorial.PopText(false, Enum.PreferredInput.Touch)
			== "FULL! Get close and face the yellow POP pad!",
		"Touch out-of-range pop wording"
	)

	-- Readability bounds from issue #289.
	assert(Config.Tutorial.HintHeightPx >= 44, "Hint banner is at least 44 px tall")
	assert(Config.Tutorial.HintMinTextPx >= 16, "Hint text never shrinks below 16 px")

	print("Tutorial.spec: 12 passed")
end
