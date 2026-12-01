--!strict
-- Pure geometry and rules for the hillside candy-cane stairs + log lodge (issue #236).
-- Shared by the client builder (HillsideLodge) and server (LodgeGuestbook) so seats,
-- guestbook reach checks, stair steps, piano pitch and decor exclusion stay in sync.

export type LodgeCfg = {
	Center: Vector3,
	FaceAt: Vector3,
	HillHeight: number,
	HillRadii: { number },
	StairStartZ: number,
	StairEndZ: number,
	StairWidth: number,
	StepCount: number,
	SkipHillRadius: number,
	SkipStairHalfX: number,
	SkipStairExtraZ: number,
}

export type StairStep = {
	index: number,
	z: number,
	topY: number,
	rise: number,
	depth: number,
	isRed: boolean,
}

export type SeatSpot = { cf: CFrame, size: Vector3 }
export type StampEntry = { name: string, sticker: number }

local LodgeMath = {}

LodgeMath.WIDTH = 18
LodgeMath.DEPTH = 14
LodgeMath.FLOOR = 0.4 -- floor top above HillHeight
LodgeMath.WALL_HEIGHT = 10
LodgeMath.WALL = 0.8
LodgeMath.DOOR_WIDTH = 6
LodgeMath.DOOR_HEIGHT = 7.5
LodgeMath.HEARTH_Z = 5.8
LodgeMath.BENCH_Z = 1.6
LodgeMath.BENCH_HEIGHT = 1.4
LodgeMath.PIANO_X = -6.8
LodgeMath.PIANO_Z = 0.5
LodgeMath.PIANO_BENCH_X = -4.6
LodgeMath.CIDER_X = 6.2
LodgeMath.CIDER_Z = 2.2
LodgeMath.GUESTBOOK_X = 6.0
LodgeMath.GUESTBOOK_Z = -3.4

local BENCH_SEAT_SIZE = Vector3.new(2.0, 0.2, 1.5)
local PIANO_SEAT_SIZE = Vector3.new(2.2, 0.2, 1.3)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Ground-level CFrame at the hill center with -Z pointing toward FaceAt (the plaza/village).
function LodgeMath.baseCFrame(cfg: LodgeCfg): CFrame
	local center = flat(cfg.Center)
	local faceAt = flat(cfg.FaceAt)
	if (faceAt - center).Magnitude < 1e-4 then
		return CFrame.new(center)
	end
	return CFrame.lookAt(center, faceAt)
end

-- World XZ points sampled by GroundSnap so client geometry and server seats share the same lift.
function LodgeMath.groundSamplePoints(base: CFrame, cfg: LodgeCfg): { Vector3 }
	local r = cfg.HillRadii[1] or 20
	return {
		base.Position,
		(base * CFrame.new(r, 0, 0)).Position,
		(base * CFrame.new(-r, 0, 0)).Position,
		(base * CFrame.new(0, 0, r)).Position,
		(base * CFrame.new(0, 0, cfg.StairStartZ)).Position,
	}
end

function LodgeMath.lodgeBase(base: CFrame, cfg: LodgeCfg): CFrame
	return base * CFrame.new(0, cfg.HillHeight, 0)
end

function LodgeMath.guestbookPosition(lodgeBase: CFrame): Vector3
	return (lodgeBase * CFrame.new(
		LodgeMath.GUESTBOOK_X,
		LodgeMath.FLOOR + 3.4,
		LodgeMath.GUESTBOOK_Z
	)).Position
end

-- Seats in lodgeBase local space: two on the fireside bench facing the hearth, one at the piano.
function LodgeMath.seatSpots(): { SeatSpot }
	local seatY = LodgeMath.FLOOR + LodgeMath.BENCH_HEIGHT + BENCH_SEAT_SIZE.Y / 2
	local spots: { SeatSpot } = {}
	for _, x in { -1.3, 1.3 } do
		local at = Vector3.new(x, seatY, LodgeMath.BENCH_Z)
		local target = Vector3.new(x, seatY, LodgeMath.HEARTH_Z)
		table.insert(spots, { cf = CFrame.lookAt(at, target), size = BENCH_SEAT_SIZE })
	end
	local pianoAt = Vector3.new(LodgeMath.PIANO_BENCH_X, seatY, LodgeMath.PIANO_Z)
	local pianoTarget = Vector3.new(LodgeMath.PIANO_X, seatY, LodgeMath.PIANO_Z)
	table.insert(spots, { cf = CFrame.lookAt(pianoAt, pianoTarget), size = PIANO_SEAT_SIZE })
	return spots
end

-- Candy-cane stair steps from StairStartZ (ground) up to StairEndZ (summit plateau).
function LodgeMath.stairSteps(cfg: LodgeCfg): { StairStep }
	local count = math.max(1, cfg.StepCount)
	local run = cfg.StairEndZ - cfg.StairStartZ
	local depth = run / count
	local rise = cfg.HillHeight / count
	local steps: { StairStep } = {}
	for i = 1, count do
		table.insert(steps, {
			index = i,
			z = cfg.StairStartZ + (i - 0.5) * depth,
			topY = i * rise,
			rise = rise,
			depth = depth,
			isRed = i % 2 == 0,
		})
	end
	return steps
end

-- True when flat point p lies inside the hillside or stair corridor (used by ChristmasDecor fill).
function LodgeMath.covers(p: Vector3, cfg: LodgeCfg): boolean
	if (flat(p) - flat(cfg.Center)).Magnitude < cfg.SkipHillRadius then
		return true
	end
	local rel = LodgeMath.baseCFrame(cfg):PointToObjectSpace(flat(p))
	return math.abs(rel.X) <= cfg.SkipStairHalfX
		and rel.Z >= cfg.StairStartZ - cfg.SkipStairExtraZ
		and rel.Z <= 0
end

function LodgeMath.validSticker(value: any, count: number): boolean
	return typeof(value) == "number" and value % 1 == 0 and value >= 1 and value <= count
end

-- Remote payload check: exactly one argument, and it is a valid sticker index.
function LodgeMath.validStampArgs(count: number, ...: any): boolean
	return select("#", ...) == 1 and LodgeMath.validSticker((...), count)
end

function LodgeMath.canStamp(lastAt: number?, now: number, cooldown: number): boolean
	return lastAt == nil or now - lastAt >= cooldown
end

function LodgeMath.withinReach(a: Vector3, b: Vector3, reach: number): boolean
	return (a - b).Magnitude <= reach
end

-- Appends a guestbook stamp, dropping the oldest entries when above cap.
function LodgeMath.appendStamp(
	stamps: { StampEntry },
	entry: StampEntry,
	cap: number
): { StampEntry }
	local limit = math.max(1, cap)
	local out: { StampEntry } = {}
	local startAt = math.max(1, #stamps - limit + 2)
	for i = startAt, #stamps do
		table.insert(out, stamps[i])
	end
	table.insert(out, entry)
	return out
end

function LodgeMath.noteSpeed(semitone: number, baseSpeed: number): number
	return baseSpeed * (2 ^ (semitone / 12))
end

return table.freeze(LodgeMath)
