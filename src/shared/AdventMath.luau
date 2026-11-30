--!strict

local Config = require(script.Parent.Config)
local REWARDS = Config.Season.Advent
local AdventMath = { GiftDay = 25 }

function AdventMath.Date(now: number): (number, number?)
	local date = os.date("!*t", now)
	return date.year, if date.month == 12 then date.day else nil
end

function AdventMath.IsOpened(mask: number, door: number): boolean
	return bit32.btest(mask, bit32.lshift(1, door - 1))
end

function AdventMath.Open(mask: number, door: number): number
	return bit32.bor(mask, bit32.lshift(1, door - 1))
end

function AdventMath.CanClaimGift(day: number?, mask: number, claimed: boolean): boolean
	return day == AdventMath.GiftDay and mask ~= 0 and not claimed
end

function AdventMath.Reward(day: number): (number?, string?)
	if day == AdventMath.GiftDay then
		return REWARDS.GiftCoins, nil
	end
	return REWARDS.DoorCoins[day], REWARDS.DoorCosmetics[day]
end

return table.freeze(AdventMath)
