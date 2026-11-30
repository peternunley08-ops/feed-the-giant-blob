--!strict
-- Studio command bar: require(game.ReplicatedStorage.Shared["AdventMath.spec"])()

local Advent = require(script.Parent.AdventMath)

return function()
	local start = DateTime.fromUniversalTime(2026, 12, 1).UnixTimestamp
	local _, before = Advent.Date(start - 1)
	assert(before == nil, "board appeared in November")
	local _, after = Advent.Date(start + 31 * 86400)
	assert(after == nil, "board appeared in January")

	local last = 0
	for door = 1, 24 do
		local year, day = Advent.Date(start + (door - 1) * 86400)
		assert(year == 2026 and day == door, "door opens on the wrong UTC date")
		local coins, cosmetic = Advent.Reward(door)
		assert(coins and coins > last, "coins must increase each day")
		assert(
			(cosmetic ~= nil) == (door == 7 or door == 14 or door == 24),
			"wrong cosmetic milestone"
		)
		last = coins
	end

	local mask = Advent.Open(Advent.Open(0, 1), 24)
	assert(Advent.IsOpened(mask, 1) and Advent.IsOpened(mask, 24), "opened doors were lost")
	assert(not Advent.IsOpened(mask, 2) and not Advent.IsOpened(0, 24), "unopened door marked open")
	assert(Advent.Open(mask, 24) == mask, "opening a door twice changed progress")
	local _, gift = Advent.Date(start + 24 * 86400)
	assert(Advent.CanClaimGift(gift, mask, false))
	assert(not Advent.CanClaimGift(gift, 0, false), "gift opened without any doors")
	assert(not Advent.CanClaimGift(gift, mask, true), "gift opened twice")
	assert(not Advent.CanClaimGift(24, mask, false), "gift opened early")
	assert(not Advent.CanClaimGift(26, mask, false), "gift opened late")
	assert(Advent.Reward(26) == nil, "extra day had a reward")
end
