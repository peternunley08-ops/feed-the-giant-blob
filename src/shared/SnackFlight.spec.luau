--!strict
local life = require(script.Parent.Config).BlobLife
local flight = require(script.Parent.SnackFlight)

return function()
	local release = life.ThrowSeconds * life.ThrowPeak
	assert(release < life.FlightDuration - life.GulpLead, "Release before the mouth opens")
	assert(flight.Progress(release, true) == 0, "Carry the food to the top of the swing")
	assert(flight.Progress(release, false) > 0, "Helpers launch without a hand")
	local start, target = Vector3.new(0, 2, 0), Vector3.new(20, 8, 0)
	for _, fps in { 15, 30, 60, 144 } do
		local t = flight.Progress(math.ceil(life.FlightDuration * fps) / fps, true)
		assert(
			flight.Position(start, target, 5, t) == target,
			"Even a late frame lands on the mouth"
		)
	end
	assert(flight.Position(start, target, 5, 0.5).Y == 10, "Lift over the midpoint")
	assert(
		flight.Scale(0.5) == 1 and flight.Scale(1) > 0 and flight.Scale(1) < 0.5,
		"Shrink at contact"
	)
end
