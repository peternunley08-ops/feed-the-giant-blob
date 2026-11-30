--!strict
-- Pure cap and once logic for inviter thank-you rewards (issue #150).

local SECONDS_PER_DAY = 86400

local ReferralThanksMath = {}

function ReferralThanksMath.UtcDayIndex(now: number): number
	if typeof(now) ~= "number" or now ~= now or math.abs(now) == math.huge then
		return 0
	end
	return now // SECONDS_PER_DAY
end

export type CapState = { Day: number, Count: number }

-- True when a referred joiner's first POP should attempt an inviter gift.
function ReferralThanksMath.ShouldRewardFirstPop(
	popsBefore: number,
	referredByUserId: number,
	alreadyRewarded: boolean
): boolean
	return popsBefore == 0
		and not alreadyRewarded
		and typeof(referredByUserId) == "number"
		and referredByUserId > 0
		and referredByUserId % 1 == 0
end

-- True once an inviter has enough rewarded joins and has not had the Buddy Burger yet.
function ReferralThanksMath.ShouldGrantBuddyBurger(
	joins: number,
	milestone: number,
	alreadyGiven: boolean
): boolean
	return not alreadyGiven and joins >= milestone
end

-- Returns whether another gift is allowed today and the updated counter state after granting.
function ReferralThanksMath.TryConsumeDailyGrant(
	state: CapState,
	cap: number,
	now: number
): (boolean, CapState)
	if typeof(cap) ~= "number" or cap < 1 or cap % 1 ~= 0 then
		return false, state
	end
	local day = ReferralThanksMath.UtcDayIndex(now)
	local count = if state.Day == day then state.Count else 0
	if count >= cap then
		return false, { Day = day, Count = count }
	end
	return true, { Day = day, Count = count + 1 }
end

return table.freeze(ReferralThanksMath)
