--!strict
--[[
DropMath: the pure rules for Surprise drops (issue #78). The server calls these to roll a
drop and pick its landing spot; the client calls Odds() for the info panel. No game state
lives here, so DropMath.spec can check every rule from the Studio command bar.
]]

local Config = require(script.Parent.Config)

export type Odds = { id: string, name: string, percent: number }
-- A circle the drop must not land in, in the pad's local X/Z (studs).
export type Blocker = { x: number, z: number, radius: number }
-- The free area drops are sampled from: everything outside a circle of radius `inner`
-- around (x, z), in the pad's local X/Z (studs). The blob sits at the center.
export type Ring = { x: number, z: number, inner: number }
-- The front apron: the grass just off the pad toward PlotSpawn, used once the blob leaves no
-- room on the pad. All in the pad's local X/Z (studs). A spot must be between `inner` and
-- `outer` from (x, z), within `halfAngle` (radians) of the outward direction (dirX, dirZ),
-- outside the pad square of half-size padHalfX by padHalfZ, and within `reach` of the spawn
-- pad at (spawnX, spawnZ) so a player standing there can tap it.
export type Apron = {
	x: number,
	z: number,
	inner: number,
	outer: number,
	dirX: number,
	dirZ: number,
	halfAngle: number,
	padHalfX: number,
	padHalfZ: number,
	spawnX: number,
	spawnZ: number,
	reach: number,
}

local DropMath = {}

local settings = Config.SurpriseDrops

local function totalWeight(): number
	local total = 0
	for _, kind in settings.Kinds do
		total += math.max(kind.Weight, 0)
	end
	return total
end

-- The sum of the (non-negative) kind weights. The server spawns nothing when it is 0.
function DropMath.TotalWeight(): number
	return totalWeight()
end

-- Weights as percents rounded to 0.1 that always add up to exactly 100 (largest
-- remainder), so the odds panel never shows a total of 99.9% or 100.1%.
function DropMath.BalancedPercents(weights: { number }): { number }
	local total = 0
	for _, weight in weights do
		total += math.max(weight, 0)
	end
	local tenths: { number } = {}
	local remainders: { number } = {}
	local order: { number } = {}
	local used = 0
	for index, weight in weights do
		local exact = if total > 0 then math.max(weight, 0) / total * 1000 else 0
		tenths[index] = math.floor(exact)
		remainders[index] = exact - tenths[index]
		used += tenths[index]
		table.insert(order, index)
	end
	if total > 0 then
		table.sort(order, function(a: number, b: number): boolean
			return remainders[a] > remainders[b]
		end)
		for step = 1, 1000 - used do
			local index = order[(step - 1) % #order + 1]
			tenths[index] += 1
		end
	end
	local percents: { number } = {}
	for index, value in tenths do
		percents[index] = value / 10
	end
	return percents
end

-- Each kind's chance as a percent, in Config order (for the odds panel). Rounded to 0.1 and
-- balanced so the numbers shown add up to 100%.
function DropMath.Odds(): { Odds }
	local weights: { number } = {}
	for index, kind in settings.Kinds do
		weights[index] = kind.Weight
	end
	local percents = DropMath.BalancedPercents(weights)
	local odds: { Odds } = {}
	for index, kind in settings.Kinds do
		table.insert(odds, { id = kind.Id, name = kind.Name, percent = percents[index] })
	end
	return odds
end

-- The Gift Box's inside: the chance it holds a Snack Pile (the rest is a Coin Bag).
function DropMath.GiftSnackPercent(): number
	local snack = math.max(settings.GiftSnackWeight, 0)
	local total = snack + math.max(settings.GiftCoinWeight, 0)
	return if total > 0 then snack / total * 100 else 50
end

-- "45%", "2.5%": whole numbers when exact, one decimal otherwise.
function DropMath.FormatPercent(percent: number): string
	local rounded = math.round(percent * 10) / 10
	if rounded % 1 == 0 then
		return string.format("%d%%", rounded)
	end
	return string.format("%.1f%%", rounded)
end

-- Rolls a kind id. `roll` is a number in [0, 1).
function DropMath.KindForRoll(roll: number): string
	local target = math.clamp(roll, 0, 1) * totalWeight()
	local running = 0
	for _, kind in settings.Kinds do
		running += math.max(kind.Weight, 0)
		if target < running then
			return kind.Id
		end
	end
	return settings.Kinds[#settings.Kinds].Id
end

-- The Gift Box's inside for a roll in [0, 1): "SnackPile" or "CoinBag".
function DropMath.GiftForRoll(roll: number): string
	return if roll * 100 < DropMath.GiftSnackPercent() then "SnackPile" else "CoinBag"
end

function DropMath.IsKind(id: any): boolean
	if typeof(id) ~= "string" then
		return false
	end
	for _, kind in settings.Kinds do
		if kind.Id == id then
			return true
		end
	end
	return false
end

function DropMath.KindName(id: string): string
	for _, kind in settings.Kinds do
		if kind.Id == id then
			return kind.Name
		end
	end
	return id
end

-- Mass for a Snack Pile: a share of the current POP mass, so it scales with every tier.
function DropMath.SnackMass(popMass: number, multiplier: number): number
	return math.max(popMass * settings.SnackMassShare * multiplier, 0)
end

-- Coins before Bonuses for a Coin Bag: CoinIncomeSeconds of the player's throwing income.
-- `coinsPerThrow` is the food's coins times the tier's coin multiplier.
function DropMath.CoinBase(coinsPerThrow: number, cooldown: number, multiplier: number): number
	if not (cooldown > 0) then
		return 1
	end
	return math.max(
		1,
		math.floor(coinsPerThrow / cooldown * settings.CoinIncomeSeconds * multiplier)
	)
end

-- The drop's own reach from its center in X/Z: its hitbox's half-diagonal, so a drop whose
-- center is farther than (radius + DropExtent) from a circle's center never overlaps it.
DropMath.DropExtent = settings.HitboxSize * math.sqrt(2) * 0.5

-- The blob's footprint radius in X/Z. The server's Body is a Ball, whose footprint is a
-- circle of half its size; any other part shape gets its half-diagonal so corners count.
function DropMath.BlobRadius(sizeX: number, sizeZ: number, isBall: boolean): number
	if isBall then
		return math.max(sizeX, sizeZ) * 0.5
	end
	return math.sqrt(sizeX * sizeX + sizeZ * sizeZ) * 0.5
end

-- How close a drop's center may come to the blob's center at spawn time: the blob's
-- radius, the drop's own reach and BlobClearance.
function DropMath.RingInner(blobRadius: number): number
	return blobRadius + DropMath.DropExtent + settings.BlobClearance
end

local function isFree(x: number, z: number, blockers: { Blocker }): boolean
	for _, blocker in blockers do
		local dx, dz = x - blocker.x, z - blocker.z
		if dx * dx + dz * dz < blocker.radius * blocker.radius then
			return false
		end
	end
	return true
end

-- Picks a free landing spot on a pad of half-size halfX by halfZ (pad-local studs), keeping
-- `margin` from the edge, outside `ring.inner` around the blob and out of every blocker.
--
-- It samples straight from the ring between ring.inner and the farthest corner of the
-- landing square (uniform by area), so a big blob does not waste tries on spots it covers.
-- Spots that fall off the square or in a blocker are retried. Returns nil when the ring is
-- empty or no free spot turns up in Config.SurpriseDrops.SpotTries tries; the server then
-- skips this drop quietly. `nextNumber` returns a number in [0, 1).
function DropMath.PickSpot(
	nextNumber: () -> number,
	halfX: number,
	halfZ: number,
	margin: number,
	ring: Ring,
	blockers: { Blocker }
): (number?, number?)
	local spanX, spanZ = halfX - margin, halfZ - margin
	if spanX <= 0 or spanZ <= 0 then
		return nil, nil
	end
	local farX = spanX + math.abs(ring.x)
	local farZ = spanZ + math.abs(ring.z)
	local outerSq = farX * farX + farZ * farZ
	local innerSq = math.max(ring.inner, 0) ^ 2
	if innerSq >= outerSq then
		return nil, nil
	end
	for _ = 1, settings.SpotTries do
		local angle = nextNumber() * 2 * math.pi
		local radius = math.sqrt(innerSq + nextNumber() * (outerSq - innerSq))
		local x = ring.x + radius * math.cos(angle)
		local z = ring.z + radius * math.sin(angle)
		if math.abs(x) <= spanX and math.abs(z) <= spanZ and isFree(x, z, blockers) then
			return x, z
		end
	end
	return nil, nil
end

-- Picks a free landing spot on the front apron (see Apron), out of every blocker. Samples
-- uniform by area from the arc between apron.inner and apron.outer, centered on the outward
-- direction; spots on the pad, too far from the spawn pad or in a blocker are retried.
-- Returns nil when the arc is empty or no free spot turns up in SpotTries tries.
function DropMath.PickApronSpot(
	nextNumber: () -> number,
	apron: Apron,
	blockers: { Blocker }
): (number?, number?)
	local innerSq = math.max(apron.inner, 0) ^ 2
	local outerSq = math.max(apron.outer, 0) ^ 2
	if innerSq >= outerSq or apron.halfAngle <= 0 or apron.reach <= 0 then
		return nil, nil
	end
	local facing = math.atan2(apron.dirZ, apron.dirX)
	local reachSq = apron.reach * apron.reach
	for _ = 1, settings.SpotTries do
		local angle = facing + (nextNumber() * 2 - 1) * apron.halfAngle
		local radius = math.sqrt(innerSq + nextNumber() * (outerSq - innerSq))
		local x = apron.x + radius * math.cos(angle)
		local z = apron.z + radius * math.sin(angle)
		local onPad = math.abs(x) < apron.padHalfX and math.abs(z) < apron.padHalfZ
		local sx, sz = x - apron.spawnX, z - apron.spawnZ
		if not onPad and sx * sx + sz * sz <= reachSq and isFree(x, z, blockers) then
			return x, z
		end
	end
	return nil, nil
end

return table.freeze(DropMath)
