--!strict
-- Home map areas (issue #337): where each area sits. Pure math shared by the server prompts,
-- the client builders, the winter decor fill and HomeAreasLayout.spec.

local Config = require(script.Parent.Config)

local cfg = Config.HomeAreas

export type Area = typeof(cfg.List[1])

local HomeAreasLayout = {}

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function HomeAreasLayout.center(area: Area): Vector3
	local a = math.rad(area.Angle)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * area.Ring
end

-- Ground-level frame at the area center; -Z (LookVector) faces the plaza.
function HomeAreasLayout.baseCFrame(area: Area): CFrame
	return CFrame.lookAt(HomeAreasLayout.center(area), Vector3.zero)
end

-- Compass angle in degrees, [0, 360), from one area's center toward another's (0 = +Z, 90 = +X).
function HomeAreasLayout.bearing(fromArea: Area, toArea: Area): number
	local d = HomeAreasLayout.center(toArea) - HomeAreasLayout.center(fromArea)
	return math.deg(math.atan2(d.X, d.Z)) % 360
end

function HomeAreasLayout.promptPosition(area: Area): Vector3
	return HomeAreasLayout.baseCFrame(area) * area.PromptOffset
end

-- `count` points on the floor edge, for ground snapping and the overlap spec.
function HomeAreasLayout.rim(area: Area, count: number): { Vector3 }
	local c = HomeAreasLayout.center(area)
	local points: { Vector3 } = {}
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		table.insert(points, c + Vector3.new(math.cos(a), 0, math.sin(a)) * area.Radius)
	end
	return points
end

-- True inside any area (plus DecorMargin), so the winter decor fill leaves it clear.
function HomeAreasLayout.covers(p: Vector3): boolean
	for _, area in cfg.List do
		if flatDist(p, HomeAreasLayout.center(area)) <= area.Radius + cfg.DecorMargin then
			return true
		end
	end
	return false
end

function HomeAreasLayout.byId(id: string): Area?
	for _, area in cfg.List do
		if area.Id == id then
			return area
		end
	end
	return nil
end

return table.freeze(HomeAreasLayout)
