--!strict
-- Ground-snap math and downward raycast sampling for village buildings.
-- Base height is the highest sample (so nothing is buried); skirt depth reaches the lowest.

local Config = require(script.Parent.Config)

local HOMES = Config.Season.Scenes.Homes

local GroundSnap = {}

local function finite(y: number): boolean
	return y == y and math.abs(y) ~= math.huge
end

-- Pure height math: given sampled ground Y values, return (baseY, skirtDepth).
-- Nonfinite values are skipped. With no usable sample the building stays at its layout
-- height (0, 0); a spread below epsilon adds no skirt.
function GroundSnap.fit(heights: { number }, epsilon: number?): (number, number)
	local eps = if epsilon ~= nil then epsilon else HOMES.SkirtEpsilon
	local lo, hi = math.huge, -math.huge
	for _, y in heights do
		if finite(y) then
			lo = math.min(lo, y)
			hi = math.max(hi, y)
		end
	end
	if hi < lo then
		return 0, 0
	end
	local spread = hi - lo
	return hi, if spread < eps then 0 else spread
end

-- Raycast straight down at each world XZ point against `surfaces` only (Terrain, the map
-- ground), so players, props and other buildings never lift a house. Water is ignored.
-- Misses are left out, not counted as 0: fit() places on the hits it gets.
function GroundSnap.sample(points: { Vector3 }, surfaces: { Instance }): { number }
	local startY = HOMES.RayStartY
	local down = Vector3.new(0, -startY * 2, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = surfaces
	params.IgnoreWater = true
	local heights: { number } = {}
	for _, p in points do
		local hit = workspace:Raycast(Vector3.new(p.X, startY, p.Z), down, params)
		if hit then
			table.insert(heights, hit.Position.Y)
		end
	end
	return heights
end

return GroundSnap
