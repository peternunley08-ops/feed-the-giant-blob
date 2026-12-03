--!strict
-- Where follower `index` of `count` stands relative to its owner. Rows of up to PER_ROW pets
-- sit side by side behind the owner; bigger groups add rows farther back and stagger every
-- other row by half a spot, so nobody hides behind another pet. Pure math, client visuals only.

local FormationMath = {}

local PER_ROW = 5
local ROW_GAP = 1.1 -- row distance as a multiple of the side spacing

-- Returns (lateral, back): studs to the owner's right and studs farther behind than the
-- first row. Counts up to PER_ROW give back = 0 and a centred line.
function FormationMath.Spot(index: number, count: number, spacing: number): (number, number)
	local rows = math.max(1, math.ceil(count / PER_ROW))
	local row = math.clamp(math.floor((index - 1) / PER_ROW), 0, rows - 1)
	local inRow = if row < rows - 1 then PER_ROW else count - PER_ROW * (rows - 1)
	local place = index - PER_ROW * row
	local lateral = (place - (inRow + 1) / 2) * spacing
	if row % 2 == 1 then
		lateral += spacing / 2
	end
	return lateral, row * spacing * ROW_GAP
end

return table.freeze(FormationMath)
