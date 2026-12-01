--!strict
-- Which two sky moods are showing at server time `now`, and how far the first has faded into
-- the second (0..1, smoothstep). Each mood holds, then blends into the next; the list loops.

local SkyMoods = {}

-- shortcut: moods are untyped tables (any), see Config.Season.Sky.Moods; type them if a third caller appears.
function SkyMoods.pick(
	moods: { any },
	holdSeconds: number,
	blendSeconds: number,
	now: number
): (any, any, number)
	local slot = holdSeconds + blendSeconds
	local t = now % (slot * #moods)
	local index = math.floor(t / slot)
	local into = t - index * slot
	local alpha = 0
	if into > holdSeconds then
		local x = (into - holdSeconds) / blendSeconds
		alpha = x * x * (3 - 2 * x)
	end
	return moods[index + 1], moods[(index + 1) % #moods + 1], alpha
end

return table.freeze(SkyMoods)
