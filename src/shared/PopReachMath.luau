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

function PopReachMath.canPop(
	position: Vector3,
	look: Vector3,
	anchor: Vector3,
	button: Vector3
): boolean
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude == 0 or (button - position).Magnitude > reach.PromptRange then
		return false
	end

	-- The anchor stays at ground level as the body grows taller.
	return inReach(anchor - position, forward.Unit, reach.BlobRange)
		or inReach(button - position, forward.Unit, reach.ButtonRange)
end

return table.freeze(PopReachMath)
