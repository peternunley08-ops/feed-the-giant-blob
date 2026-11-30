--!strict

export type BadgeTable = { [string]: number }

local BadgesMath = {}

function BadgesMath.BadgeId(badges: BadgeTable, milestone: string): number
	local id = badges[milestone]
	if typeof(id) ~= "number" or id ~= id or id < 0 or id % 1 ~= 0 then
		return 0
	end
	return id
end

function BadgesMath.ShouldAward(id: number): boolean
	return id > 0
end

function BadgesMath.AllTiersUnlocked(
	tiersUnlocked: { [string]: boolean },
	tierNames: { string }
): boolean
	for _, name in tierNames do
		if tiersUnlocked[name] ~= true then
			return false
		end
	end
	return #tierNames > 0
end

function BadgesMath.AnyDexRowClaimed(rows: { [string]: boolean }): boolean
	for _, claimed in rows do
		if claimed == true then
			return true
		end
	end
	return false
end

function BadgesMath.StreakDay7(dailyStreak: number, rewardDays: number): boolean
	return rewardDays > 0 and dailyStreak >= rewardDays
end

return table.freeze(BadgesMath)
