--!strict

export type State = {
	area: string,
	pending: string?,
	since: number,
}

local AreaBannerMath = {}

function AreaBannerMath.step(
	state: State?,
	area: string,
	now: number,
	debounce: number
): (State, boolean)
	if not state or area == state.area then
		return { area = area, since = now }, false
	end
	if area ~= state.pending then
		return { area = state.area, pending = area, since = now }, false
	end
	if now - state.since >= debounce then
		return { area = area, since = now }, true
	end
	return state, false
end

-- Each area's banner shows the first time, then waits out the cooldown before it shows again.
function AreaBannerMath.due(
	lastShown: { [string]: number },
	area: string,
	now: number,
	cooldown: number
): boolean
	local last = lastShown[area]
	return last == nil or now - last >= cooldown
end

return AreaBannerMath
