--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["NumberFormatter.spec"])()

local NumberFormatter = require(script.Parent.NumberFormatter)

return function()
	local function check(value: number, expected: string)
		local got = NumberFormatter.Compact(value)
		assert(
			got == expected,
			string.format("%s -> expected %s, got %s", tostring(value), expected, got)
		)
	end

	check(0, "0")
	check(999, "999")
	check(1250, "1,250")
	check(9999, "9,999")
	check(10000, "10K")
	check(12500, "12.5K")
	check(999999, "999.9K") -- never "1000K"
	check(1000000, "1M")
	check(2400000, "2.4M")
	check(3800000000, "3.8B")
	check(1.5e12, "1.5T")
	check(-12500, "-12.5K")
	check(0 / 0, "0") -- nan
	check(math.huge, "999T+")
	check(1e20, "999T+")
	print("NumberFormatter.spec: 15 passed")
end
