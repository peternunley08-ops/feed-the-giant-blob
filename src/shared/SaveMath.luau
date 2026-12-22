--!strict
-- Pure rules for player saves, used by server/PlayerData.luau.

local SaveMath = {}

-- Adds a receipt id and drops the oldest ones past the limit. Roblox only replays recent receipts.
function SaveMath.rememberReceipt(ids: { string }, id: string, limit: number)
	table.insert(ids, id)
	while #ids > limit do
		table.remove(ids, 1)
	end
end

-- A save written by a newer server must not be loaded (and then overwritten) by an older one.
function SaveMath.canLoad(savedSchema: any, serverSchema: number): boolean
	if savedSchema == nil then
		return true -- saves from before the field existed
	end
	return typeof(savedSchema) == "number" and savedSchema <= serverSchema
end

return table.freeze(SaveMath)
