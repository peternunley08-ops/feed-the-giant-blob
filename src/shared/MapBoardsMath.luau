--!strict
-- Where the picture boards and plaza props stand (issue #335). Pure math so the spec can check
-- every spot against the plots, paths, worlds and snow piles without Studio.
-- Each spot is a ground-level (Y = 0) CFrame whose front face (LookVector) faces the viewer.

local Config = require(script.Parent.Config)
local WorldMath = require(script.Parent.WorldMath)

export type Spot = { id: string, cframe: CFrame }

local CFG = Config.MapBoards

local MapBoardsMath = {}

-- A spot on the plaza ring at `degrees` (X = cos, Z = sin), facing the Great Gloop like the
-- plaza leaderboards do.
function MapBoardsMath.PlazaCFrame(degrees: number): CFrame
	local angle = math.rad(degrees)
	local p = Vector3.new(math.cos(angle), 0, math.sin(angle)) * CFG.PlazaRadius
	return CFrame.lookAt(p, Vector3.zero)
end

-- Beside a world gate on the approach side, clear of the arch, facing arriving players.
function MapBoardsMath.GateBoardCFrame(worldId: string): CFrame?
	local gate = WorldMath.GateCFrame(worldId)
	return if gate then gate * CFrame.new(CFG.GateSideStuds, 0, -CFG.GateForwardStuds) else nil
end

-- The bell and the confetti button share the Fun spot, one on each side.
function MapBoardsMath.BellCFrame(): CFrame
	return MapBoardsMath.PlazaCFrame(CFG.Angles.Fun) * CFrame.new(-CFG.FunSideStuds, 0, 0)
end

function MapBoardsMath.ConfettiCFrame(): CFrame
	return MapBoardsMath.PlazaCFrame(CFG.Angles.Fun) * CFrame.new(CFG.FunSideStuds, 0, 0)
end

function MapBoardsMath.Spots(): { Spot }
	local spots: { Spot } = {
		{ id = "HowTo", cframe = MapBoardsMath.PlazaCFrame(CFG.Angles.HowTo) },
		{ id = "NextWorld", cframe = MapBoardsMath.PlazaCFrame(CFG.Angles.NextWorld) },
		{ id = "Tasks", cframe = MapBoardsMath.PlazaCFrame(CFG.Angles.Tasks) },
		{ id = "Bounce", cframe = MapBoardsMath.PlazaCFrame(CFG.Angles.Bounce) },
		{ id = "Bell", cframe = MapBoardsMath.BellCFrame() },
		{ id = "Confetti", cframe = MapBoardsMath.ConfettiCFrame() },
	}
	for index = 2, WorldMath.Count() do
		local entry = WorldMath.ByIndex(index)
		local cframe = entry and MapBoardsMath.GateBoardCFrame(entry.Id)
		if entry and cframe then
			table.insert(spots, { id = entry.Id, cframe = cframe })
		end
	end
	return spots
end

-- Server check for a bell ring: standing at the bell (flat distance) and off cooldown.
function MapBoardsMath.CanRing(at: Vector3?, lastAt: number?, now: number): boolean
	if not at then
		return false
	end
	local bell = MapBoardsMath.BellCFrame().Position
	if Vector3.new(at.X - bell.X, 0, at.Z - bell.Z).Magnitude > CFG.BellReach then
		return false
	end
	return lastAt == nil or now - lastAt >= CFG.BellCooldownSeconds
end

return table.freeze(MapBoardsMath)
