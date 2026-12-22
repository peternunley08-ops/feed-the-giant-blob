--!strict

local Config = require(script.Parent.Config)
local SaveMath = require(script.Parent.SaveMath)

return function()
	local ids: { string } = {}
	for i = 1, 5 do
		SaveMath.rememberReceipt(ids, tostring(i), 3)
	end
	assert(table.concat(ids, ",") == "3,4,5", "keep the newest receipts in order")
	assert(Config.Saves.MaxReceipts >= 100, "keep enough receipts to catch every replay")

	assert(SaveMath.canLoad(nil, 1), "older saves have no schema")
	assert(SaveMath.canLoad(1, 1) and SaveMath.canLoad(1, 2), "same or older schema loads")
	assert(not SaveMath.canLoad(2, 1), "a newer save must not load on an old server")
	assert(not SaveMath.canLoad("1", 1), "a broken schema must not load")
end
