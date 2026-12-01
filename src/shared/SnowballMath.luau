--!strict
-- Pure rules for harmless snowballs (issue #222): is a throw aim believable, how far the
-- player may aim, how many snowballs a player may hold, and the arc a thrown one flies.
-- The server checks every client request with these; the client uses clampAim to stay in range.

local SnowballMath = {}

local function isFinite(n: number): boolean
	return n == n and math.abs(n) < math.huge
end

-- True for a Vector3 whose three numbers are all real (no NaN, no infinity).
function SnowballMath.isFiniteVector(value: any): boolean
	return typeof(value) == "Vector3"
		and isFinite(value.X)
		and isFinite(value.Y)
		and isFinite(value.Z)
end

function SnowballMath.validAim(value: any, origin: Vector3, maxDistance: number): boolean
	return SnowballMath.isFiniteVector(value) and (value - origin).Magnitude <= maxDistance
end

-- Pulls a far aim point back onto the edge of the allowed range (client convenience).
function SnowballMath.clampAim(origin: Vector3, aim: Vector3, maxDistance: number): Vector3
	local offset = aim - origin
	if offset.Magnitude <= maxDistance then
		return aim
	end
	return origin + offset.Unit * maxDistance
end

function SnowballMath.canAct(lastAt: number?, now: number, cooldown: number): boolean
	return lastAt == nil or now - lastAt >= cooldown
end

-- Adds to a held count, never above the cap.
function SnowballMath.addCount(count: number, add: number, cap: number): number
	return math.min(cap, count + add)
end

function SnowballMath.canLaunch(
	mine: number,
	total: number,
	perPlayerCap: number,
	totalCap: number
): boolean
	return mine < perPlayerCap and total < totalCap
end

-- A soft lob from `start` that lands on `aim`. The flight lasts distance / speed seconds
-- (kept between the two limits), so a closer target gets a gentler throw.
-- Returns the launch velocity and the flight time.
function SnowballMath.launchVelocity(
	start: Vector3,
	aim: Vector3,
	speed: number,
	gravity: number,
	minSeconds: number,
	maxSeconds: number
): (Vector3, number)
	local offset = aim - start
	local seconds = math.clamp(offset.Magnitude / speed, minSeconds, maxSeconds)
	return offset / seconds + Vector3.new(0, gravity * seconds / 2, 0), seconds
end

return table.freeze(SnowballMath)
