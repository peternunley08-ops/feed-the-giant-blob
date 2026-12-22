--!strict
-- Compact numbers for tight HUD labels: 1,250 / 12.5K / 2.4M / 3.8B. Exact balances stay
-- available through MegaPopMath.Commas (tooltips, stores).

local MegaPopMath = require(script.Parent.MegaPopMath)

local NumberFormatter = {}

local STEPS = {
	{ limit = 1e6, divisor = 1e3, suffix = "K" },
	{ limit = 1e9, divisor = 1e6, suffix = "M" },
	{ limit = 1e12, divisor = 1e9, suffix = "B" },
	{ limit = 1e15, divisor = 1e12, suffix = "T" },
}

-- Whole numbers below `plainBelow` (default 10,000) keep commas; bigger ones get one decimal
-- that is dropped when it is .0. nan shows 0; values past 999.9T show "999T+".
function NumberFormatter.Compact(value: number, plainBelow: number?): string
	if value ~= value then
		return "0"
	end
	local sign = if value < 0 then "-" else ""
	local n = math.abs(value)
	if n < (plainBelow or 10000) then
		return sign .. MegaPopMath.Commas(math.floor(n + 0.5))
	end
	for _, step in STEPS do
		if n < step.limit then
			-- floor, not round, so 999,999 reads 999.9K and never "1000K"
			local scaled = math.floor(n / step.divisor * 10) / 10
			local text = if scaled % 1 == 0
				then string.format("%d", scaled)
				else string.format("%.1f", scaled)
			return sign .. text .. step.suffix
		end
	end
	return sign .. "999T+"
end

return table.freeze(NumberFormatter)
