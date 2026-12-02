--!strict
-- Pure rules and gate geometry for Worlds v1 (issue #301):
-- Spawn (1x) -> Sky Islands (1.5x, 900 coins) -> Hillside Lodge (2.25x, 4,500 coins).

local Config = require(script.Parent.Config)
local LodgeMath = require(script.Parent.LodgeMath)

export type WorldEntry = {
	Id: string,
	Name: string,
	Price: number,
	CoinMultiplier: number,
	ZoneRadius: number?,
	GateRadius: number?,
	GateOffsetZ: number?,
}

local WorldMath = {}
local LIST = Config.Worlds.List :: { WorldEntry }

-- World geometry and unlocks are shared by both looks.
function WorldMath.Style(christmas: boolean?): "holiday" | "all-year"
	local isHoliday = if christmas == nil then Config.Season.Christmas else christmas
	return if isHoliday then "holiday" else "all-year"
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function WorldMath.Count(): number
	return #LIST
end

function WorldMath.ByIndex(index: number): WorldEntry?
	return LIST[index]
end

function WorldMath.IndexById(id: any): number?
	if typeof(id) ~= "string" then
		return nil
	end
	for index, entry in LIST do
		if entry.Id == id then
			return index
		end
	end
	return nil
end

function WorldMath.SanitizeUnlocked(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 1 or value == math.huge then
		return 1
	end
	return math.clamp(math.floor(value), 1, #LIST)
end

function WorldMath.NextWorld(unlocked: number): (number?, WorldEntry?)
	local nextIndex = WorldMath.SanitizeUnlocked(unlocked) + 1
	local entry = LIST[nextIndex]
	return if entry then nextIndex else nil, entry
end

function WorldMath.NeedMore(price: number, cash: number): number
	local safeCash = if typeof(cash) == "number" and cash == cash then cash else 0
	return math.max(0, math.ceil(price - safeCash))
end

-- Checks valid id, strict sequential order, and coins >= Price.
function WorldMath.CanUnlock(
	unlocked: number,
	targetId: any,
	cash: number
): (boolean, string, number?)
	local targetIndex = WorldMath.IndexById(targetId)
	if not targetIndex then
		return false, "unknown", nil
	end
	local current = WorldMath.SanitizeUnlocked(unlocked)
	if targetIndex <= current then
		return false, "unlocked", nil
	end
	if targetIndex ~= current + 1 then
		return false, "order", nil
	end
	local price = LIST[targetIndex].Price
	local need = WorldMath.NeedMore(price, cash)
	if need > 0 then
		return false, "coins", need
	end
	return true, "ok", targetIndex
end

-- shortcut: applies highest unlocked world multiplier since plots stay at spawn in v1;
-- switch to zone-based when world blobs exist inside each world.
function WorldMath.CoinMultiplier(unlocked: number): number
	return LIST[WorldMath.SanitizeUnlocked(unlocked)].CoinMultiplier
end

function WorldMath.WorldName(unlocked: number): string
	return LIST[WorldMath.SanitizeUnlocked(unlocked)].Name
end

-- Ground-level (Y = 0) gate CFrame whose LookVector (-Z) faces approaching players from Spawn.
function WorldMath.GateCFrame(worldId: string): CFrame?
	local index = WorldMath.IndexById(worldId)
	local entry = if index then LIST[index] else nil
	if not entry then
		return nil
	end
	if worldId == "SkyIslands" then
		local islands = Config.Season.Islands
		local angle = islands.Stones.StartAngle
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local center = Vector3.new(islands.Deck.Center.X, 0, islands.Deck.Center.Z)
		local pos = center + dir * (entry.GateRadius or 22.5)
		return CFrame.lookAt(pos, pos + dir)
	elseif worldId == "HillsideLodge" then
		return LodgeMath.baseCFrame(Config.Season.Lodge)
			* CFrame.new(0, 0, entry.GateOffsetZ or -31.5)
	end
	return nil
end

-- Returns which world zone `position` is physically inside (1 = Spawn, 2 = Sky Islands, 3 = Hillside Lodge).
function WorldMath.ZoneIndexAt(position: Vector3): number
	local sky = LIST[2]
	if sky and flatDist(position, Config.Season.Islands.Deck.Center) <= (sky.ZoneRadius or 21) then
		return 2
	end
	local lodge = LIST[3]
	if lodge then
		local cfg = Config.Season.Lodge
		if flatDist(position, cfg.Center) <= (lodge.ZoneRadius or 24) then
			return 3
		end
		local base = LodgeMath.baseCFrame(cfg)
		local rel = base:PointToObjectSpace(Vector3.new(position.X, 0, position.Z))
		local onStairs = math.abs(rel.X) <= cfg.StairWidth / 2 + 2
			and rel.Z >= cfg.StairStartZ - 0.5
			and rel.Z <= 0
		if onStairs then
			return 3
		end
	end
	return 1
end

return table.freeze(WorldMath)
