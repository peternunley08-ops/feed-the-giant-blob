--!strict
-- Can the camera see a ball? Lets decor loops skip moving things that are out of view.

export type View = { cframe: CFrame, tanX: number, secX: number, tanY: number, secY: number }

local ViewMath = {}

-- Loops move decor a frame before it is drawn. This much extra view on every side keeps a fast
-- camera turn from showing where something was when it was last in view.
local MARGIN = math.rad(10)
local WIDEST = math.rad(85) -- tan flips sign at 90

local function edge(halfAngle: number): (number, number)
	local angle = math.min(halfAngle + MARGIN, WIDEST)
	return math.tan(angle), 1 / math.cos(angle)
end

-- Make one per frame, then test any number of balls against it.
function ViewMath.of(camera: Camera): View
	local size = camera.ViewportSize
	local halfY = math.rad(camera.FieldOfView / 2)
	local tanX, secX = edge(math.atan(math.tan(halfY) * size.X / math.max(size.Y, 1)))
	local tanY, secY = edge(halfY)
	return { cframe = camera.CFrame, tanX = tanX, secX = secX, tanY = tanY, secY = secY }
end

-- The camera looks down its -Z. Each side of the view is a plane through the camera, and a ball
-- is in view until it is fully past one. Nothing divides by depth, so balls beside, behind or
-- around the camera come out right too.
function ViewMath.sees(view: View, center: Vector3, radius: number): boolean
	local at = view.cframe:PointToObjectSpace(center)
	local depth = -at.Z
	return math.abs(at.X) <= depth * view.tanX + radius * view.secX
		and math.abs(at.Y) <= depth * view.tanY + radius * view.secY
end

return table.freeze(ViewMath)
