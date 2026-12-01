--!strict
-- Pure layout, jumpability and pentatonic pitch math for SkyIslands (issue #215).

export type StoneSlot = {
	index: number,
	position: Vector3,
	angle: number,
}

export type SpiralParams = {
	center: Vector3,
	count: number,
	startY: number,
	endY: number,
	startRadius: number,
	endRadius: number,
	startAngle: number,
	turns: number,
}

local SkyIslandsMath = {}

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Returns `count` spiral stepping stones rising evenly from startY toward endY.
function SkyIslandsMath.spiralStones(p: SpiralParams): { StoneSlot }
	local out: { StoneSlot } = {}
	if p.count < 1 then
		return out
	end
	local denom = math.max(p.count - 1, 1)
	for i = 1, p.count do
		local u = (i - 1) / denom
		local y = p.startY + (p.endY - p.startY) * ((i - 1) / p.count)
		local r = p.startRadius + (p.endRadius - p.startRadius) * u
		local angle = p.startAngle + u * p.turns * 2 * math.pi
		table.insert(out, {
			index = i,
			position = Vector3.new(
				p.center.X + math.cos(angle) * r,
				y,
				p.center.Z + math.sin(angle) * r
			),
			angle = angle,
		})
	end
	return out
end

-- Ascending pentatonic PlaybackSpeed for stone `index` (1-based).
function SkyIslandsMath.pentatonicPitch(index: number, baseSpeed: number, steps: { number }): number
	local n = #steps
	local zero = index - 1
	local octave = math.floor(zero / n)
	local semitones = octave * 12 + steps[zero % n + 1]
	return baseSpeed * (2 ^ (semitones / 12))
end

-- Checks that a default Roblox jump (JumpPower 50) can climb from y = 0 through every stone
-- and onto the deck.
function SkyIslandsMath.isJumpable(
	stones: { StoneSlot },
	deckCenter: Vector3,
	deckRadius: number,
	stoneWidth: number,
	maxUp: number,
	maxAcross: number
): (boolean, string?)
	if #stones == 0 then
		return false, "no stones"
	end
	if stones[1].position.Y > maxUp then
		return false, "first stone too high"
	end
	for i = 1, #stones - 1 do
		local a, b = stones[i].position, stones[i + 1].position
		local rise = b.Y - a.Y
		if rise > maxUp then
			return false, ("step %d rise %.2f > %.2f"):format(i, rise, maxUp)
		end
		local across = flatDist(a, b)
		if across > maxAcross then
			return false, ("step %d span %.2f > %.2f"):format(i, across, maxAcross)
		end
	end
	local last = stones[#stones].position
	local finalRise = deckCenter.Y - last.Y
	if finalRise > maxUp then
		return false, ("final rise %.2f > %.2f"):format(finalRise, maxUp)
	end
	local finalGap = math.max(0, flatDist(last, deckCenter) - deckRadius - stoneWidth / 2)
	if finalGap > maxAcross - stoneWidth then
		return false, ("final gap %.2f too wide"):format(finalGap)
	end
	return true, nil
end

return SkyIslandsMath
