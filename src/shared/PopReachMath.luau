--!strict

local reach = require(script.Parent.Config).PopReach
local PopReachMath = {}

local function inReach(offset: Vector3, forward: Vector3, range: number): boolean
	if offset.Magnitude > range then
		return false
	end
	local flat = Vector3.new(offset.X, 0, offset.Z)
	return flat.Magnitude > 0 and forward:Dot(flat.Unit) >= reach.MinFacingDot
end

-- How far from the anchor a body this wide can be popped. A full blob is up to 84 studs across,
-- so a fixed reach would send the player inside it. The cap stops short of the spawn pad.
function PopReachMath.blobRange(bodySize: Vector3): number
	local surface = math.max(bodySize.X, bodySize.Z) / 2
	return math.clamp(surface + reach.SurfaceMargin, reach.BlobRange, reach.BlobRangeMax)
end

-- The prompt sits on the button, on the far side of the blob from the spawn pad.
function PopReachMath.promptRange(bodySize: Vector3): number
	return PopReachMath.blobRange(bodySize) + reach.ButtonOffset
end

function PopReachMath.canPop(
	position: Vector3,
	look: Vector3,
	anchor: Vector3,
	button: Vector3,
	bodySize: Vector3
): boolean
	local forward = Vector3.new(look.X, 0, look.Z)
	if
		forward.Magnitude == 0
		or (button - position).Magnitude > PopReachMath.promptRange(bodySize)
	then
		return false
	end

	-- The anchor stays at ground level as the body grows taller.
	return inReach(anchor - position, forward.Unit, PopReachMath.blobRange(bodySize))
		or inReach(button - position, forward.Unit, reach.ButtonRange)
end

return table.freeze(PopReachMath)
