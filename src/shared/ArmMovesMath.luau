--!strict
-- Arm angles for the avatar's throw and POP cheer (client/ArmMoves.luau). Pure math.
-- Degrees raise the arm forward: 0 hangs down, 90 points ahead, 180 is straight up.

local ArmMovesMath = {}

type Key = { number } -- { time share, degrees }

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- Reads an angle from keys that run from time 0 to 1.
function ArmMovesMath.sample(keys: { Key }, t: number): number
	local at = math.clamp(t, 0, 1)
	for index = 2, #keys do
		local from, to = keys[index - 1], keys[index]
		if at <= to[1] then
			local k = (at - from[1]) / math.max(to[1] - from[1], 1e-6)
			return from[2] + (to[2] - from[2]) * smooth(k)
		end
	end
	return keys[#keys][2]
end

-- How much the move replaces the walk or idle pose: in fast, out over the last share.
function ArmMovesMath.weight(t: number, blendIn: number, blendOut: number): number
	if t <= 0 or t >= 1 then
		return 0
	end
	return math.min(smooth(math.min(t / blendIn, 1)), smooth(math.min((1 - t) / blendOut, 1)))
end

return table.freeze(ArmMovesMath)
