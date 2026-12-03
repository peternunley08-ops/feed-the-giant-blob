--!strict
-- Studio command bar during Play:
-- require(game.Players.LocalPlayer.PlayerScripts.Client["ThrowController.spec"])()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local ThrowController = require(script.Parent.ThrowController)

return function()
	local feedback = Config.ThrowFeedback
	assert(feedback.CooldownSeconds >= 0.5, "Too-far feedback has a sane throttle")
	assert(feedback.GuideSeconds > 0, "Blob guide stays visible briefly")

	-- Throttle: first alert fires immediately; rapid retries within cooldown stay quiet.
	assert(
		ThrowController.ShouldNotifyTooFar(-math.huge, 10, feedback.CooldownSeconds),
		"First out-of-range throw notifies"
	)
	assert(
		not ThrowController.ShouldNotifyTooFar(10, 10.4, feedback.CooldownSeconds),
		"Retry inside cooldown is throttled"
	)
	assert(
		ThrowController.ShouldNotifyTooFar(
			10,
			10 + feedback.CooldownSeconds,
			feedback.CooldownSeconds
		),
		"Retry once cooldown elapses notifies again"
	)

	-- Guide arrow/marker: visible while timer is active, player is out of range, and blob exists.
	assert(
		ThrowController.ShouldShowGuide(12.5, 10.5, false, true),
		"Guide shows while timer is active and player is far from blob"
	)
	assert(
		not ThrowController.ShouldShowGuide(12.5, 12.5, false, true),
		"Guide hides when timer expires"
	)
	assert(
		not ThrowController.ShouldShowGuide(12.5, 10.5, true, true),
		"Guide hides immediately once player walks back into range"
	)
	assert(
		not ThrowController.ShouldShowGuide(12.5, 10.5, false, false),
		"Guide stays off when own blob or character is missing"
	)

	-- Hold-to-feed: only a held press, with no menu open, and a ready arm throws again.
	assert(ThrowController.ShouldHoldThrow(true, false, 0.5, 0.5), "Held press throws at cooldown")
	assert(not ThrowController.ShouldHoldThrow(true, false, 0.2, 0.5), "Waits out the cooldown")
	assert(not ThrowController.ShouldHoldThrow(false, false, 9, 0.5), "Released press stops")
	assert(not ThrowController.ShouldHoldThrow(true, true, 9, 0.5), "Open menu pauses the hold")

	print("ThrowController.spec: 11 passed")
end
