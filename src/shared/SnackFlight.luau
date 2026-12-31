--!strict
local life = require(script.Parent.Config).BlobLife
local SnackFlight = {}

-- The first beats belong to the hand. Arrival stays on the same clock for every throw.
function SnackFlight.Progress(elapsed: number, swing: boolean): number
	local release = if swing then life.ThrowSeconds * life.ThrowPeak else 0
	return math.clamp((elapsed - release) / (life.FlightDuration - release), 0, 1)
end

function SnackFlight.Scale(t: number): number
	local u = math.clamp((t - life.SnackShrinkAt) / (1 - life.SnackShrinkAt), 0, 1)
	return 1 - (1 - life.SnackContactScale) * u * u * (3 - 2 * u)
end

function SnackFlight.Position(from: Vector3, target: Vector3, height: number, t: number): Vector3
	return from:Lerp(target, t) + Vector3.yAxis * (4 * height * t * (1 - t))
end

return table.freeze(SnackFlight)
