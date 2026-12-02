--!strict
-- Pure math for SkyLap (issue #281): candy-arch geometry and course visibility.

local SkyLapMath = {}

export type ArchLayout = {
	radius: number,
	centerY: number,
	legHeight: number,
	joints: { Vector3 },
}

-- Half circle over the gate opening (top flush with height/2), with straight legs to -height/2.
function SkyLapMath.archLayout(width: number, height: number, segments: number): ArchLayout
	local radius = width / 2
	local centerY = height / 2 - radius
	local step = math.pi / segments
	local joints: { Vector3 } = {}
	for k = 0, segments do
		local angle = k * step
		table.insert(
			joints,
			Vector3.new(radius * math.cos(angle), centerY + radius * math.sin(angle), 0)
		)
	end
	return {
		radius = radius,
		centerY = centerY,
		legHeight = math.max(centerY + height / 2, 0),
		joints = joints,
	}
end

-- Show the arches only while the player is flying a lap or standing near the start gate.
function SkyLapMath.shouldShow(
	playerPos: Vector3?,
	startPos: Vector3?,
	showDistance: number,
	active: boolean
): boolean
	if active then
		return true
	end
	if not playerPos or not startPos then
		return false
	end
	return (startPos - playerPos).Magnitude <= showDistance
end

return table.freeze(SkyLapMath)
