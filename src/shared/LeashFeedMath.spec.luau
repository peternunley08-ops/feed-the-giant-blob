--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["LeashFeedMath.spec"])()

local Config = require(script.Parent.Config)
local LeashFeedMath = require(script.Parent.LeashFeedMath)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-5
end

return function()
	local s = Config.LeashFeed
	local origin = Vector3.new(0, 5, 0)

	-- Walking adds charge per flat stud; height changes are ignored.
	local walked = LeashFeedMath.Advance(0, origin, Vector3.new(6, 50, 0), 0.5, s)
	assert(near(walked, 6 * s.WalkChargePerStud), "walking should add flat distance only")

	-- Charge never passes the max.
	local capped = LeashFeedMath.Advance(s.WalkChargeMax - 1, origin, Vector3.new(8, 5, 0), 0.5, s)
	assert(capped == s.WalkChargeMax, "charge should clamp to WalkChargeMax")

	-- Standing still drains, and never below zero.
	local drained = LeashFeedMath.Advance(10, origin, origin, 0.5, s)
	assert(near(drained, 10 - s.WalkChargeDecayPerSecond * 0.5), "idle should decay")
	assert(LeashFeedMath.Advance(0.1, origin, origin, 5, s) == 0, "decay should stop at zero")
	local held = LeashFeedMath.Advance(s.WalkChargeMax, origin, origin, 5, s)
	assert(held == s.WalkChargeMax, "a full charge should hold while waiting")

	-- A teleport-sized step changes nothing, in either direction.
	local far = Vector3.new(s.TeleportStepStuds + 1, 5, 0)
	assert(LeashFeedMath.Advance(30, origin, far, 0.5, s) == 30, "teleport should not charge")
	local justUnder = Vector3.new(s.TeleportStepStuds, 5, 0)
	assert(LeashFeedMath.Advance(0, origin, justUnder, 0.5, s) > 0, "a legal step should charge")

	-- Cooldown and per-minute cap.
	local recent = LeashFeedMath.Recent({}, 100)
	assert(LeashFeedMath.CanDeliver(recent, 100, s), "first delivery should be allowed")
	recent = LeashFeedMath.Record(recent, 100)
	assert(
		not LeashFeedMath.CanDeliver(recent, 100 + s.DeliveryCooldownSeconds - 1, s),
		"cooldown should block"
	)
	local step = s.DeliveryCooldownSeconds
	for index = 1, s.DeliveryMaxPerMinute - 1 do
		local at = 100 + step * index
		assert(LeashFeedMath.CanDeliver(recent, at, s), "delivery after cooldown should pass")
		recent = LeashFeedMath.Record(recent, at)
	end
	local blockedAt = 100 + step * s.DeliveryMaxPerMinute
	if blockedAt - 100 < 60 then
		assert(not LeashFeedMath.CanDeliver(recent, blockedAt, s), "per-minute cap should block")
	end

	-- Old deliveries fall out of the window.
	assert(#LeashFeedMath.Recent(recent, 100 + 60) == #recent - 1, "first delivery should expire")
	assert(#LeashFeedMath.Recent(recent, 100 + 600) == 0, "all deliveries should expire")
end
