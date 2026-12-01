--!strict
-- Pure rules for the wish lantern dock (issue #216): where the dock and basket are, whether a
-- release request is allowed, the server's live-lantern cap, and the lantern's flight path.
-- The server and every client call the same functions, so nobody has to send positions over time.

export type Live = { seed: number, endsAt: number }

export type FlightCfg = {
	MinSeconds: number,
	MaxSeconds: number,
	RiseStuds: number,
	DriftStuds: number,
	AimAt: Vector3,
	HeadingSpreadDeg: number,
	LiftSeconds: number,
	SwayStuds: number,
	SwayRate: number,
	BobStuds: number,
	BobRate: number,
	RollDeg: number,
}

export type BasketCfg = {
	DockAngle: number,
	DockLength: number,
	ShoreGap: number,
	BasketX: number,
	BasketInset: number,
	DeckTop: number,
}

export type Flight = {
	duration: number,
	heading: Vector3, -- unit, flat
	swayPhase: number,
	bobPhase: number,
}

local WishLanternMath = {}

-- A lake dock: starts `shoreGap` past the lake edge at `angleDeg` and faces the lake center.
function WishLanternMath.dockCFrame(
	center: Vector3,
	radius: number,
	angleDeg: number,
	shoreGap: number
): CFrame
	local a = math.rad(angleDeg)
	local edge = center + Vector3.new(math.cos(a), 0, math.sin(a)) * (radius + shoreGap)
	return CFrame.lookAt(edge, center)
end

-- The basket's spot on the deck, facing the lake like the dock.
function WishLanternMath.basketCFrame(center: Vector3, radius: number, cfg: BasketCfg): CFrame
	return WishLanternMath.dockCFrame(center, radius, cfg.DockAngle, cfg.ShoreGap)
		* CFrame.new(cfg.BasketX, cfg.DeckTop, -(cfg.DockLength - cfg.BasketInset))
end

-- The color the client sent must be a whole number that names one of the presets.
function WishLanternMath.validColor(value: any, count: number): boolean
	return typeof(value) == "number" and value % 1 == 0 and value >= 1 and value <= count
end

function WishLanternMath.canRelease(lastAt: number?, now: number, cooldown: number): boolean
	return lastAt == nil or now - lastAt >= cooldown
end

function WishLanternMath.withinReach(a: Vector3, b: Vector3, reach: number): boolean
	return (a - b).Magnitude <= reach
end

-- Adds a lantern to the live list. Expired ones leave first; if the list is still full the
-- oldest is dropped. Returns the new list and the dropped lantern's seed (nil if none).
function WishLanternMath.admit(
	live: { Live },
	entry: Live,
	now: number,
	cap: number
): ({ Live }, number?)
	local kept: { Live } = {}
	for _, item in live do
		if item.endsAt > now then
			table.insert(kept, item)
		end
	end
	local dropped: number? = nil
	if #kept >= cap then
		local oldest = table.remove(kept, 1)
		dropped = if oldest then oldest.seed else nil
	end
	table.insert(kept, entry)
	return kept, dropped
end

-- Everything about a lantern's path that comes from its seed.
function WishLanternMath.flight(seed: number, start: Vector3, cfg: FlightCfg): Flight
	local rng = Random.new(seed)
	local toward = cfg.AimAt - start
	local flat = Vector3.new(toward.X, 0, toward.Z)
	local base = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
	local turn = math.rad(cfg.HeadingSpreadDeg) * rng:NextNumber(-1, 1)
	local heading = CFrame.Angles(0, turn, 0):VectorToWorldSpace(base)
	return {
		duration = rng:NextNumber(cfg.MinSeconds, cfg.MaxSeconds),
		heading = heading,
		swayPhase = rng:NextNumber(0, 2 * math.pi),
		bobPhase = rng:NextNumber(0, 2 * math.pi),
	}
end

-- Where the lantern is `t` seconds after release, and how far it rolls (radians).
function WishLanternMath.pose(
	flight: Flight,
	start: Vector3,
	t: number,
	cfg: FlightCfg
): (Vector3, number)
	local u = math.clamp(t / flight.duration, 0, 1)
	local lift = u * u * (3 - 2 * u) -- slow start and a slow finish
	local ease = math.min(1, t / cfg.LiftSeconds)
	local sway = math.sin(t * cfg.SwayRate + flight.swayPhase)
	local side = Vector3.new(-flight.heading.Z, 0, flight.heading.X)
	local bob = cfg.BobStuds * math.sin(t * cfg.BobRate + flight.bobPhase)
	local pos = start
		+ flight.heading * (cfg.DriftStuds * u)
		+ side * (cfg.SwayStuds * sway * ease)
		+ Vector3.new(0, cfg.RiseStuds * lift + bob * ease, 0)
	return pos, math.rad(cfg.RollDeg) * sway * ease
end

-- 0 while the lantern is bright, rising to 1 over the last `fadeSeconds` before `endT`.
function WishLanternMath.fade(t: number, endT: number, fadeSeconds: number): number
	return math.clamp((t - (endT - fadeSeconds)) / fadeSeconds, 0, 1)
end

return table.freeze(WishLanternMath)
