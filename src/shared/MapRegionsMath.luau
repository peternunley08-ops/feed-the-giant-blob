--!strict
-- Map regions (issue #365): where each region's landmark and ground patch sit. Pure math shared
-- by MapRegions.client, the winter decor fill and MapRegionsMath.spec.

local Config = require(script.Parent.Config)
local Schedule = require(script.Parent.Schedule)

local cfg = Config.MapRegions

export type Region = typeof(cfg.List[1])

local MapRegionsMath = {}

local function polar(degrees: number, ring: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * ring
end

-- Landmark center on the ground (Angle = atan2(Z, X) in degrees, like HomeAreas).
function MapRegionsMath.center(region: Region): Vector3
	return polar(region.Angle, region.Ring)
end

-- Ground frame at the landmark; -Z (LookVector) faces the plaza.
function MapRegionsMath.baseCFrame(region: Region): CFrame
	return CFrame.lookAt(MapRegionsMath.center(region), Vector3.zero)
end

function MapRegionsMath.tintCenter(region: Region): Vector3
	return polar(region.TintAngle, cfg.TintRing)
end

-- Area boundaries follow the visible ground patches. Unpainted ground is Blob Plaza.
function MapRegionsMath.atPosition(p: Vector3): Region
	for _, region in cfg.List do
		if region.Ring > 0 then
			local center = MapRegionsMath.tintCenter(region)
			if Vector3.new(p.X - center.X, 0, p.Z - center.Z).Magnitude <= cfg.TintRadius then
				return region
			end
		end
	end
	return cfg.List[1]
end

-- True on any landmark footprint (plus DecorMargin), so the winter decor fill leaves it clear.
function MapRegionsMath.covers(p: Vector3): boolean
	for _, region in cfg.List do
		local c = MapRegionsMath.center(region)
		local d = Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude
		if region.Ring > 0 and d <= region.Radius + cfg.DecorMargin then
			return true
		end
	end
	return false
end

-- True before WinterUntil (a Pacific time): the light winter touches still show.
function MapRegionsMath.isWinter(nowUtc: number): boolean
	local u = cfg.WinterUntil
	return nowUtc < Schedule.PacificToUtc(u.Year, u.Month, u.Day, u.Hour, u.Minute)
end

return table.freeze(MapRegionsMath)
