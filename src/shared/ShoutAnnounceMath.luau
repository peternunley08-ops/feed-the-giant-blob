--!strict

local ShoutAnnounceMath = {}

function ShoutAnnounceMath.MayAnnounce(
	lastAt: number?,
	now: number,
	cooldownSeconds: number
): boolean
	if cooldownSeconds <= 0 then
		return true
	end
	if typeof(lastAt) ~= "number" then
		return true
	end
	return now - lastAt >= cooldownSeconds
end

return table.freeze(ShoutAnnounceMath)
