--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["ThrowArc.spec"])()

local ThrowArc = require(script.Parent.ThrowArc)

local JUICE: ThrowArc.Juice = {
	Ease = 1.35,
	LaunchShare = 0.18,
	LaunchFrom = 0.55,
	LaunchOvershoot = 1.15,
	SwallowShare = 0.14,
	SwallowTo = 0.6,
}

local function near(a: number, b: number, label: string)
	assert(math.abs(a - b) < 1e-4, `{label}: expected {b}, got {a}`)
end

return function()
	near(ThrowArc.Progress(0, 1.35), 0, "progress starts at 0")
	near(ThrowArc.Progress(1, 1.35), 1, "progress ends at 1")
	assert(ThrowArc.Progress(0.5, 1.35) < 0.5, "eased progress lags at mid-flight")
	near(ThrowArc.Progress(0.5, 1), 0.5, "ease 1 keeps the old constant speed")
	near(ThrowArc.Progress(-1, 1.35), 0, "clamped below")
	near(ThrowArc.Progress(2, 1.35), 1, "clamped above")

	local start, target = Vector3.new(0, 0, 0), Vector3.new(10, 0, 0)
	near((ThrowArc.Position(start, target, 4, 0) - start).Magnitude, 0, "starts at the hand")
	near((ThrowArc.Position(start, target, 4, 1) - target).Magnitude, 0, "ends at the mouth")
	near(ThrowArc.Position(start, target, 4, 0.5).Y, 4, "apex height at mid-flight")

	near(ThrowArc.Scale(0, JUICE), JUICE.LaunchFrom, "released small")
	local peak = ThrowArc.Scale(JUICE.LaunchShare * 0.6, JUICE)
	near(peak, JUICE.LaunchOvershoot, "overshoots during the pop")
	near(ThrowArc.Scale(JUICE.LaunchShare, JUICE), 1, "settles to 1 after the pop")
	near(ThrowArc.Scale(0.5, JUICE), 1, "full size mid-flight")
	near(ThrowArc.Scale(1, JUICE), JUICE.SwallowTo, "swallowed small at the mouth")
	assert(ThrowArc.Scale(0.9, JUICE) < 1, "shrinking during the swallow")
	print("ThrowArc.spec passed")
end
