--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["BabyAnims.spec"])()

local BabyAnims = require(script.Parent.BabyAnims)
local BabySpecies = require(script.Parent.BabySpecies)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

-- Angles compare by direction, so a full turn counts as rest.
local function nearAngle(a: number, b: number): boolean
	return near(math.cos(a), math.cos(b)) and near(math.sin(a), math.sin(b))
end

local function isRest(p: BabyAnims.Pose): boolean
	return near(p.Lift, 0)
		and nearAngle(p.Pitch, 0)
		and nearAngle(p.Yaw, 0)
		and nearAngle(p.Roll, 0)
		and near(p.Wide, 1)
		and near(p.Tall, 1)
end

return function()
	-- Every species' move exists, so no pet silently stands still.
	for name, species in BabySpecies do
		assert(BabyAnims.Moves[species.Anim], name .. " has an unknown move " .. species.Anim)
	end
	for move in BabyAnims.Moves do
		-- Starts and ends at rest, so stopping never snaps.
		assert(isRest(BabyAnims.pose(move, 0)), move .. " should start at rest")
		assert(isRest(BabyAnims.pose(move, 1)), move .. " should end at rest")
		assert(isRest(BabyAnims.Moves[move](0)), move .. " curve should start at rest")
		assert(isRest(BabyAnims.Moves[move](1)), move .. " curve should end at rest")
		local moved = false
		for i = 1, 19 do
			local p = BabyAnims.pose(move, i / 20)
			assert(
				p.Wide > 0.5 and p.Wide < 1.6 and p.Tall > 0.5 and p.Tall < 1.6,
				move .. " size out of range"
			)
			assert(p.Lift >= 0 and p.Lift < 2, move .. " lift out of range")
			moved = moved or not isRest(p)
		end
		assert(moved, move .. " should visibly move")
	end
	assert(isRest(BabyAnims.pose("NoSuchMove", 0.5)), "unknown move should rest")
	assert(
		isRest(BabyAnims.pose("Spin", -1)) and isRest(BabyAnims.pose("Spin", 2)),
		"t outside 0..1 rests"
	)
end
