--!strict
-- Pure day and eligibility rules for the blob baby gift (idea #22).

local Schedule = require(script.Parent.Schedule)

local SECONDS_PER_DAY = 86400

export type Input = {
	GiverId: number,
	FriendId: number,
	AreFriends: boolean,
	-- Giver to the friend's plot, or nil when the giver has no character.
	Distance: number?,
	MaxDistance: number,
	LastGiftDay: number,
	Now: number,
}

local BabyGiftMath = {}

-- The Pacific calendar day number for a UTC timestamp; it flips at Pacific midnight.
function BabyGiftMath.PacificDay(now: number): number
	return (now + Schedule.PacificOffsetSeconds(now)) // SECONDS_PER_DAY
end

-- True when the giver has not gifted yet on this Pacific day.
function BabyGiftMath.CanGiftToday(lastGiftDay: number, now: number): boolean
	return lastGiftDay ~= BabyGiftMath.PacificDay(now)
end

-- Returns true, or false plus why the gift is refused.
function BabyGiftMath.Check(input: Input): (boolean, string?)
	if input.GiverId == input.FriendId then
		return false, "self"
	elseif not input.AreFriends then
		return false, "notFriends"
	elseif input.Distance == nil or not (input.Distance <= input.MaxDistance) then
		return false, "tooFar"
	elseif not BabyGiftMath.CanGiftToday(input.LastGiftDay, input.Now) then
		return false, "alreadyToday"
	end
	return true, nil
end

return table.freeze(BabyGiftMath)
