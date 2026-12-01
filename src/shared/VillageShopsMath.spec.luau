--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["VillageShopsMath.spec"])()

local Config = require(script.Parent.Config)
local VillageShopsMath = require(script.Parent.VillageShopsMath)

return function()
	local S = Config.Season.Shops
	local function near(a: number, b: number, label: string)
		assert(math.abs(a - b) < 1e-4, ("%s: expected %s, got %s"):format(label, b, a))
	end

	-- 1. Spin easing starts at 0, slows down smoothly, and lands at 1.
	near(VillageShopsMath.spinEase(0), 0, "ease start")
	near(VillageShopsMath.spinEase(1), 1, "ease end")
	assert(VillageShopsMath.spinEase(0.5) > 0.5, "ease-out is front-loaded")
	local prevAngle, prevNotch = -1, -1
	for step = 0, 20 do
		local angle, notch, done = VillageShopsMath.spinState(
			step / 20 * S.WheelSpinSeconds,
			S.WheelSpinSeconds,
			S.WheelSpinTurns,
			S.WheelClickNotches
		)
		assert(angle >= prevAngle and notch >= prevNotch, "spin monotonic")
		assert(done == (step == 20), "done only at end")
		prevAngle, prevNotch = angle, notch
	end
	near(prevAngle, S.WheelSpinTurns * 2 * math.pi, "final spin angle")

	-- 2. Cat breath starts and ends at 1, peaks above 1 during the cycle.
	near(
		VillageShopsMath.breathScale(0, S.CatBreathSeconds, S.CatBreathCycles, S.CatBreathScale),
		1,
		"breath start"
	)
	near(
		VillageShopsMath.breathScale(
			S.CatBreathSeconds,
			S.CatBreathSeconds,
			S.CatBreathCycles,
			S.CatBreathScale
		),
		1,
		"breath end"
	)
	local peak = VillageShopsMath.breathScale(
		S.CatBreathSeconds / (S.CatBreathCycles * 2),
		S.CatBreathSeconds,
		S.CatBreathCycles,
		S.CatBreathScale
	)
	near(peak, 1 + S.CatBreathScale, "breath peak")

	-- 3. Floating hearts rise upward and stay hidden at start/end.
	local _, tStart = VillageShopsMath.heartMotion(
		0,
		S.CatHeartSeconds,
		1,
		S.CatHeartCount,
		S.CatHeartRise,
		S.CatHeartSpread
	)
	local offMid, tMid = VillageShopsMath.heartMotion(
		S.CatHeartSeconds * 0.5,
		S.CatHeartSeconds,
		1,
		S.CatHeartCount,
		S.CatHeartRise,
		S.CatHeartSpread
	)
	local _, tEnd = VillageShopsMath.heartMotion(
		S.CatHeartSeconds,
		S.CatHeartSeconds,
		1,
		S.CatHeartCount,
		S.CatHeartRise,
		S.CatHeartSpread
	)
	assert(tStart == 1 and tMid == 0 and tEnd == 1, "heart fades in and out")
	assert(offMid.Y > S.CatHeartRise * 0.5, "heart rises")

	-- 4. Every configured shop prompt stays >= MinPromptSpacing from Treats (#230) spots.
	assert(
		VillageShopsMath.isPromptSpaced(
			S.CoffeeCatSpot + S.CoffeeCatPromptOffset,
			S.TreatsSpots.Coffee,
			S.MinPromptSpacing
		),
		"Coffee cat prompt clears Treats spots"
	)
	assert(
		VillageShopsMath.isPromptSpaced(
			S.BakeryRegisterSpot + S.BakeryRegisterPromptOffset,
			S.TreatsSpots.Bakery,
			S.MinPromptSpacing
		),
		"Bakery register prompt clears Treats oven"
	)
	assert(
		VillageShopsMath.isPromptSpaced(
			S.SweetsPromptSpot,
			S.TreatsSpots.Sweets,
			S.MinPromptSpacing
		),
		"Sweets spin prompt clears Treats dispenser"
	)
	assert(
		not VillageShopsMath.isPromptSpaced(
			S.TreatsSpots.Coffee[1] + Vector3.new(1, 0, 0),
			S.TreatsSpots.Coffee,
			S.MinPromptSpacing
		),
		"too-close prompt fails spacing check"
	)

	-- 5. Distance check and existing Config sound IDs stay in sync.
	assert(VillageShopsMath.withinDistance(Vector3.zero, Vector3.new(3, 4, 0), 5), "inside cull")
	assert(
		not VillageShopsMath.withinDistance(Vector3.zero, Vector3.new(6, 0, 0), 5),
		"outside cull"
	)
	assert(S.CatPurrSoundId == Config.Sounds.Throw.Id, "purr uses existing Config sound")
	assert(S.RegisterSoundId == Config.Sounds.CoinDing.Id, "register uses existing coin sound")
	assert(S.WheelClickSoundId == Config.Sounds.Click.Id, "wheel uses existing click sound")
	print("VillageShopsMath.spec: 5 passed")
end
