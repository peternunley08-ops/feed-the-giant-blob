--!strict
-- Signature moves (#361): every species in BabySpecies names one of these. pose(move, t) gives
-- the offset from the pet's normal pose at progress t (0 to 1) of one play. Every move starts
-- and ends on the plain pose, so LeashPets can stop at any time without a snap.

export type Pose = {
	Lift: number, -- studs up
	Pitch: number, -- radians, forward flip
	Yaw: number, -- radians, turn
	Roll: number, -- radians, side tilt
	Wide: number, -- X and Z size multiplier
	Tall: number, -- Y size multiplier
}

local TAU = 2 * math.pi
local REST: Pose = table.freeze({ Lift = 0, Pitch = 0, Yaw = 0, Roll = 0, Wide = 1, Tall = 1 })

local function pose(
	lift: number,
	pitch: number,
	yaw: number,
	roll: number,
	wide: number,
	tall: number
): Pose
	return { Lift = lift, Pitch = pitch, Yaw = yaw, Roll = roll, Wide = wide, Tall = tall }
end

local moves: { [string]: (t: number) -> Pose } = {
	Wobble = function(t)
		return pose(0, 0, 0, math.sin(2 * TAU * t) * 0.35 * (1 - t), 1, 1)
	end,
	Squash = function(t)
		local s = math.sin(math.pi * t)
		return pose(0, 0, 0, 0, 1 + 0.35 * s, 1 - 0.4 * s)
	end,
	Spin = function(t)
		return pose(0, 0, TAU * t, 0, 1, 1)
	end,
	Roll = function(t)
		return pose(0, 0, 0, TAU * t, 1, 1)
	end,
	Pop = function(t)
		local s = math.sin(math.pi * t)
		return pose(1.2 * s, 0, 0, 0, 1 + 0.25 * s, 1 + 0.25 * s)
	end,
	Shake = function(t)
		return pose(0, 0, math.sin(6 * TAU * t) * 0.3 * (1 - t), 0, 1, 1)
	end,
	Jiggle = function(t)
		local s = math.sin(3 * TAU * t) * 0.18 * (1 - t)
		return pose(0, 0, 0, 0, 1 + s, 1 - s)
	end,
	Hop = function(t)
		return pose(1.1 * math.abs(math.sin(TAU * t)), 0, 0, 0, 1, 1)
	end,
	Float = function(t)
		return pose(0.9 * math.sin(math.pi * t), 0, 0, 0, 1, 1)
	end,
	Tumble = function(t)
		return pose(1.2 * math.sin(math.pi * t), TAU * t, 0, 0, 1, 1)
	end,
	Pulse = function(t)
		local s = 0.2 * math.sin(2 * TAU * t)
		return pose(0, 0, 0, 0, 1 + s, 1 + s)
	end,
	Stretch = function(t)
		local s = math.sin(math.pi * t)
		return pose(0, 0, 0, 0, 1 - 0.2 * s, 1 + 0.5 * s)
	end,
}

local BabyAnims = {}

BabyAnims.Moves = moves

-- Unknown moves and t outside 0..1 give the plain pose.
function BabyAnims.pose(move: string, t: number): Pose
	local fn = moves[move]
	if not fn or t <= 0 or t >= 1 then
		return REST
	end
	return fn(t)
end

return table.freeze(BabyAnims)
