--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["FeedTimingMath.spec"])()

local timing = require(script.Parent.Config).BerryBay
local mathFeed = require(script.Parent.FeedTimingMath)

return function()
	local period, half = timing.Period, timing.Window / 2
	assert(period > timing.Window and half > 0, "gold must fit inside a sweep")
	assert(timing.BonusCoins >= 0 and timing.BonusCoins % 1 == 0, "whole bonus coins")
	assert(mathFeed.Cursor(0) == 0 and mathFeed.Cursor(period) == 1, "track ends")
	assert(mathFeed.Cursor(2 * period) == 0, "return sweep")
	for _, center in { period / 2, period * 1.5, period * 1000000000.5 } do
		assert(mathFeed.InGold(center), "gold center")
		assert(mathFeed.InGold(center - half * 0.99), "just inside")
		assert(not mathFeed.InGold(center + half * 1.01), "just outside")
		assert(mathFeed.Bonus(center, 0, true, false, true) == timing.BonusCoins, "manual hit")
		assert(mathFeed.Bonus(center, 0, false, false, true) == 0, "visitor")
		assert(mathFeed.Bonus(center, 0, true, true, true) == 0, "auto")
		assert(mathFeed.Bonus(center, 0, true, false, false) == 0, "full blob")
		assert(
			mathFeed.Bonus(center + 1.25 * half, half, true, false, true) == timing.BonusCoins,
			"server compensates for travel time"
		)
		assert(mathFeed.Bonus(center + 2.5 * half, 100, true, false, true) == 0, "delay cap")
	end
end
