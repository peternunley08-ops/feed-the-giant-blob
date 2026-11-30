--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["TwinPopMath.spec"])()
]]

local TwinPopMath = require(script.Parent.TwinPopMath)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "spotlight encode decode",
		run = function()
			local encoded = TwinPopMath.EncodeSpotlight(3, 111, 222, "Ada + Bob")
			local data = TwinPopMath.DecodeSpotlight(encoded)
			if not data then
				error("decode failed", 2)
			end
			eq(data.id, 3, "id")
			eq(data.userIdA, 111, "user A")
			eq(data.userIdB, 222, "user B")
			eq(data.names, "Ada + Bob", "names")
			eq(TwinPopMath.DecodeSpotlight(nil), nil, "missing")
			eq(TwinPopMath.DecodeSpotlight("bad"), nil, "junk")
		end,
	},
	{
		name = "spotlight name with separator",
		run = function()
			local names = "A:B:C + X:Y"
			local encoded = TwinPopMath.EncodeSpotlight(9, 1, 2, names)
			local data = TwinPopMath.DecodeSpotlight(encoded)
			if not data then
				error("decode failed", 2)
			end
			eq(data.names, names, "names with colons")
			eq(TwinPopMath.EncodeSpotlight(9, 1, 2, names), encoded, "round trip")
		end,
	},
	{
		name = "cooldown empty names",
		run = function()
			local encoded = TwinPopMath.EncodeSpotlight(5, 10, 20, "")
			local data = TwinPopMath.DecodeSpotlight(encoded)
			if not data then
				error("decode failed", 2)
			end
			eq(data.names, "", "empty spotlight names")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("TwinPopMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("TwinPopMath.spec: %d passed"):format(#CASES))
end
