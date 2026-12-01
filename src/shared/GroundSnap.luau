--!strict
-- Ground-snap math and downward raycast sampling for village buildings.
-- Base height is the highest sample (so nothing is buried); skirt depth reaches the lowest.

local Config = require(script.Parent.Config)

local HOMES = Config.Season.Scenes.Homes

local GroundSnap = {}

-- Pure height math: given sampled ground Y values, return (baseY, skirtDepth).
-- Returns (0, 0) for an empty list, and 0 skirt when the spread is below epsilon.
function GroundSnap.fit(heights: { number }, epsilon: number?): (number, number)
	if #heights == 0 then
		return 0, 0
	end
	local eps = if epsilon ~= nil then epsilon else HOMES.SkirtEpsilon
	local lo, hi = heights[1], heights[1]
	for i = 2, #heights do
		local y = heights[i]
		if y < lo then
			lo = y
		end
		if y > hi then
			hi = y
		end
	end
	local spread = hi - lo
	return hi, if spread < eps then 0 else spread
end

-- Raycast straight down at each world XZ point, excluding `ignore` (e.g. the decor folder).
-- Points that hit nothing default to 0.
-- shortcut: excludes only `ignore` (not player characters); filter to Map/Terrain if late joiners ever snap onto a player.
function GroundSnap.sample(points: { Vector3 }, ignore: Instance?): { number }
	local startY = HOMES.RayStartY
	local down = Vector3.new(0, -startY * 2, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if ignore then
		params.FilterDescendantsInstances = { ignore }
	end
	local heights: { number } = table.create(#points)
	for i, p in points do
		local hit = workspace:Raycast(Vector3.new(p.X, startY, p.Z), down, params)
		heights[i] = if hit then hit.Position.Y else 0
	end
	return heights
end

return GroundSnap
