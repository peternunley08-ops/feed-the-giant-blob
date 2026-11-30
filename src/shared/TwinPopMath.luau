--!strict

export type Spotlight = {
	id: number,
	userIdA: number,
	userIdB: number,
	names: string,
}

local TwinPopMath = {}

-- One ReplicatedStorage attribute write: id, both user ids, then names (names may contain ":").
function TwinPopMath.EncodeSpotlight(
	id: number,
	userIdA: number,
	userIdB: number,
	names: string
): string
	return ("%d:%d:%d:%s"):format(math.floor(id), math.floor(userIdA), math.floor(userIdB), names)
end

function TwinPopMath.DecodeSpotlight(value: any): Spotlight?
	if typeof(value) ~= "string" then
		return nil
	end
	local idText, aText, bText, names = string.match(value, "^(%d+):(%d+):(%d+):(.*)$")
	if not idText or not aText or not bText or names == nil then
		return nil
	end
	local id = tonumber(idText)
	local userIdA = tonumber(aText)
	local userIdB = tonumber(bText)
	if not id or not userIdA or not userIdB then
		return nil
	end
	return {
		id = id,
		userIdA = userIdA,
		userIdB = userIdB,
		names = names,
	}
end

function TwinPopMath.IsPopper(spotlight: Spotlight, userId: number): boolean
	return userId == spotlight.userIdA or userId == spotlight.userIdB
end

return table.freeze(TwinPopMath)
