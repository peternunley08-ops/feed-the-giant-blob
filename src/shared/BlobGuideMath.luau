--!strict
-- Pure map data and wayfinder math for Blob Guide (issue #297).

local Bonuses = require(script.Parent.Bonuses)
local Config = require(script.Parent.Config)
local HomeAreasLayout = require(script.Parent.HomeAreasLayout)
local MegaPopMath = require(script.Parent.MegaPopMath)
local WorldMath = require(script.Parent.WorldMath)

export type WorldStatus = "unlocked" | "ready" | "saving" | "locked"
export type WorldCard = {
	id: string,
	name: string,
	status: WorldStatus,
	needMore: number,
	progress: number,
	summary: string,
	buttonText: string,
	canGuide: boolean,
}
export type Place = { Id: string, Name: string, Icon: string, Blurb: string }

local CORE_PLACES: { Place } = table.freeze({
	table.freeze({ Id = "MyBlob", Name = "My Blob", Icon = "🟢", Blurb = "Feed & POP your blob" }),
	table.freeze({
		Id = "Plaza",
		Name = "Great Gloop Plaza",
		Icon = "🌟",
		Blurb = "Gloop & boards",
	}),
})
local HOLIDAY_PLACES: { Place } = table.freeze({
	table.freeze({
		Id = "Village",
		Name = "Blobmas Village",
		Icon = "🎄",
		Blurb = "Cocoa, cookies & tree",
	}),
	table.freeze({
		Id = "Lake",
		Name = "Frozen Lake",
		Icon = "⛸",
		Blurb = "Ice skating & lanterns",
	}),
	table.freeze({
		Id = "Market",
		Name = "Winter Market",
		Icon = "🎪",
		Blurb = "Holiday stalls & tree",
	}),
})

-- Home map areas (issue #337), all year: one row per Config.HomeAreas entry.
local AREA_PLACES: { Place } = {}
for _, area in Config.HomeAreas.List do
	table.insert(
		AREA_PLACES,
		table.freeze({ Id = area.Id, Name = area.Name, Icon = area.Icon, Blurb = area.Blurb })
	)
end
table.freeze(AREA_PLACES)

local BlobGuideMath = {}

function BlobGuideMath.FlatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function BlobGuideMath.HasArrived(playerPos: Vector3, targetPos: Vector3, radius: number): boolean
	if typeof(radius) ~= "number" or radius ~= radius or radius < 0 then
		return false
	end
	local d = BlobGuideMath.FlatDistance(playerPos, targetPos)
	return d == d and d <= radius
end

function BlobGuideMath.KeyPlaces(christmas: boolean): { Place }
	local list = table.clone(CORE_PLACES)
	if christmas then
		for _, place in HOLIDAY_PLACES do
			table.insert(list, place)
		end
	end
	for _, place in AREA_PLACES do
		table.insert(list, place)
	end
	return list
end

function BlobGuideMath.WorldCards(
	unlocked: number,
	cash: number,
	_christmas: boolean
): { WorldCard }
	local safeUnlocked = WorldMath.SanitizeUnlocked(unlocked)
	local safeCash = if typeof(cash) == "number" and cash == cash and cash > 0 then cash else 0
	local cards: { WorldCard } = {}
	for index = 1, WorldMath.Count() do
		local entry = WorldMath.ByIndex(index)
		if not entry then
			continue
		end
		local mult = Bonuses.FormatMult(entry.CoinMultiplier)
		local status: WorldStatus, needMore, progress, summary, buttonText, canGuide =
			"unlocked", 0, 1, `Unlocked · ×{mult} Coins`, "Go", true
		if index == safeUnlocked + 1 then
			needMore = WorldMath.NeedMore(entry.Price, safeCash)
			local price = MegaPopMath.Commas(entry.Price)
			if needMore == 0 then
				status, summary = "ready", `READY! 🪙 {price} · ×{mult} Coins`
			else
				status = "saving"
				progress = math.clamp(safeCash / math.max(entry.Price, 1), 0, 1)
				summary = `🪙 {price} (Need {MegaPopMath.Commas(needMore)}) · ×{mult}`
			end
			buttonText = "Go to Gate"
		elseif index > safeUnlocked + 1 then
			local prev = WorldMath.ByIndex(index - 1)
			status, progress, canGuide, buttonText = "locked", 0, false, "Locked"
			summary = `Unlock {if prev then prev.Name else "previous"} first · ×{mult} Coins`
		end
		table.insert(cards, {
			id = entry.Id,
			name = entry.Name,
			status = status,
			needMore = needMore,
			progress = progress,
			summary = summary,
			buttonText = buttonText,
			canGuide = canGuide,
		})
	end
	return cards
end

-- Goal arrow (issue #335): the place id the arrow points at, or nil for no arrow.
-- Tutorial first, then a world gate the player can afford, then a feed/pop task at home.
function BlobGuideMath.GoalId(
	tutorialDone: boolean,
	unlocked: number,
	cash: number,
	taskKind: string?
): string?
	if not tutorialDone then
		return "MyBlob"
	end
	local _, nextWorld = WorldMath.NextWorld(unlocked)
	if nextWorld and WorldMath.NeedMore(nextWorld.Price, cash) == 0 then
		return nextWorld.Id
	end
	if taskKind == "feed" or taskKind == "pop" then
		return "MyBlob"
	end
	return nil
end

function BlobGuideMath.TargetPosition(
	id: string,
	unlocked: number,
	ownPlotPos: Vector3?
): (Vector3?, string?)
	local safe = WorldMath.SanitizeUnlocked(unlocked)
	if id == "MyBlob" or id == "Spawn" then
		-- no own plot yet: nothing to point at (never the plaza)
		if not ownPlotPos then
			return nil, nil
		end
		return ownPlotPos, if id == "MyBlob" then "My Blob" else "Spawn"
	elseif id == "Plaza" then
		return Vector3.zero, "Great Gloop Plaza"
	elseif id == "Village" then
		return Config.Season.Village.Center, "Blobmas Village"
	elseif id == "Lake" then
		return Config.Season.Scenes.Lake.Center, "Frozen Lake"
	elseif id == "Market" then
		return Config.Season.Scenes.Market.Center, "Winter Market"
	elseif HomeAreasLayout.byId(id) then
		local area = HomeAreasLayout.byId(id) :: HomeAreasLayout.Area
		return HomeAreasLayout.center(area), area.Name
	else
		local idx = WorldMath.IndexById(id)
		local entry = if idx and idx >= 2 then WorldMath.ByIndex(idx) else nil
		if idx and entry then
			if safe >= idx then
				return WorldMath.Destination(id), entry.Name
			end
			local gate = WorldMath.GateCFrame(id)
			return if gate then gate.Position else nil, entry.Name .. " Gate"
		end
	end
	return nil, nil
end

return table.freeze(BlobGuideMath)
