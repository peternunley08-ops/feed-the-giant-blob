--!strict
-- Self-check for the Coin Pile / coin pack income math (issue #299).
-- Run in Studio: require(game.ReplicatedStorage.Shared["BlobMath.spec"])()

local BlobMath = require(script.Parent.BlobMath)
local Config = require(script.Parent.Config)

return function()
	-- Hand-computed from Config: coins per throw = floor(food.Coins * (1 + TierCoinBonus * tier)).
	local function expected(tier: number, food: number, arm: number, seconds: number): number
		local perThrow = math.floor(Config.Foods[food].Coins * (1 + Config.TierCoinBonus * tier))
		return math.floor(perThrow * seconds / Config.ArmCooldowns[arm])
	end

	-- Coin Pile keeps its 300 s behaviour when no seconds are passed.
	assert(Config.CoinPileIncomeSeconds == 300, "Coin Pile is 5 minutes of income")
	assert(
		BlobMath.CoinPileAmount(1, 1, 1) == expected(1, 1, 1, 300),
		"default seconds = CoinPileIncomeSeconds"
	)
	assert(
		BlobMath.CoinPileAmount(2, 3, 5) == BlobMath.CoinPileAmount(2, 3, 5, 300),
		"nil seconds matches 300"
	)

	-- Packs scale with seconds and with the player's progress.
	for _, pack in Config.CoinPacks do
		assert(
			BlobMath.CoinPileAmount(2, 3, 5, pack.Seconds) == expected(2, 3, 5, pack.Seconds),
			pack.Name .. " matches the hand-computed amount"
		)
	end
	local small = BlobMath.CoinPileAmount(1, 1, 1, Config.CoinPacks[1].Seconds)
	local big = BlobMath.CoinPileAmount(1, 1, 1, Config.CoinPacks[#Config.CoinPacks].Seconds)
	assert(small > BlobMath.CoinPileAmount(1, 1, 1) and big > small, "longer packs give more")
	assert(
		BlobMath.CoinPileAmount(5, 6, 5, 3600) > BlobMath.CoinPileAmount(1, 1, 1, 3600),
		"later players get bigger packs"
	)

	-- Out-of-range saved levels clamp to the ladder instead of erroring or overpaying.
	local foods, arms = #Config.Foods, #Config.ArmCooldowns
	assert(
		BlobMath.CoinPileAmount(1, 999, 999, 3600) == expected(1, foods, arms, 3600),
		"levels clamp to the top"
	)
	assert(
		BlobMath.CoinPileAmount(1, -4, 0, 3600) == expected(1, 1, 1, 3600),
		"levels clamp to the bottom"
	)
	assert(BlobMath.CoinPileAmount(1, 1, 1, 0) == 0, "zero seconds gives nothing")
end
