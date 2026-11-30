--!strict
-- Pure route timing for Blobmas Village villagers (issue #132).

export type Route = {
	waypoints: { Vector3 },
	legDurations: { number },
	pauseDurations: { number },
}

local VillageLifeMath = {}

function VillageLifeMath.routePeriod(route: Route): number
	local total = 0
	for i, leg in route.legDurations do
		total += leg + route.pauseDurations[i]
	end
	return total
end

function VillageLifeMath.routePositionAtTime(route: Route, t: number): (Vector3, number, boolean)
	local wp = route.waypoints
	local n = #wp
	local period = VillageLifeMath.routePeriod(route)
	local phase = if period > 0 then t % period else 0
	local acc = 0
	for i = 1, n do
		local leg = route.legDurations[i]
		local pause = route.pauseDurations[i]
		if phase < acc + leg then
			local u = if leg > 0 then (phase - acc) / leg else 0
			local from = Vector3.new(wp[i].X, 0, wp[i].Z)
			local toIdx = i % n + 1
			local to = Vector3.new(wp[toIdx].X, 0, wp[toIdx].Z)
			local pos = from:Lerp(to, u)
			local flat = to - from
			-- Snow-blob eyes sit on local −Z; add π so walkers face travel.
			local yaw = if flat.Magnitude > 1e-4 then math.atan2(flat.X, flat.Z) + math.pi else 0
			return pos, yaw, false
		end
		acc += leg
		if phase < acc + pause then
			local toIdx = i % n + 1
			local pos = Vector3.new(wp[toIdx].X, 0, wp[toIdx].Z)
			return pos, 0, pause >= 0.5
		end
		acc += pause
	end
	return Vector3.new(wp[1].X, 0, wp[1].Z), 0, false
end

function VillageLifeMath.circlePositionAtTime(
	center: Vector3,
	radius: number,
	t: number,
	period: number
): (Vector3, number)
	local angle = if period > 0 then (t / period) * 2 * math.pi else 0
	local pos = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local yaw = math.atan2(tangent.X, tangent.Z) + math.pi
	return pos, yaw
end

function VillageLifeMath.twinkleWave(
	index: number,
	count: number,
	time: number,
	speed: number,
	spacing: number
): number
	local phase = (index / math.max(count, 1)) * spacing + time * speed
	return 0.45 + 0.55 * (0.5 + 0.5 * math.sin(phase))
end

return VillageLifeMath
