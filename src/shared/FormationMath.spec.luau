--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["FormationMath.spec"])()

local FormationMath = require(script.Parent.FormationMath)

return function()
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-6
	end

	-- Up to five pets: one centred line, no rows behind.
	local lateral, back = FormationMath.Spot(1, 1, 2.5)
	assert(near(lateral, 0) and near(back, 0), "a single pet sits dead behind")
	for index = 1, 3 do
		local x, z = FormationMath.Spot(index, 3, 2.5)
		assert(near(x, (index - 2) * 2.5) and near(z, 0), "three pets form one line")
	end
	local first = FormationMath.Spot(1, 5, 2)
	local last = FormationMath.Spot(5, 5, 2)
	assert(near(first, -4) and near(last, 4), "five pets fill a row")

	-- Six pets: the sixth starts a second row farther back, shifted half a spot.
	local x6, z6 = FormationMath.Spot(6, 6, 2)
	assert(near(z6, 2.2), "second row sits behind the first")
	assert(near(x6, 1), "a lone second-row pet is staggered, not dead centre")

	-- Every pet gets its own spot for any group size.
	for count = 1, 30 do
		local seen: { [string]: boolean } = {}
		for index = 1, count do
			local x, z = FormationMath.Spot(index, count, 2)
			local key = string.format("%.3f,%.3f", x, z)
			assert(not seen[key], string.format("%d of %d shares a spot", index, count))
			seen[key] = true
		end
	end
	print("FormationMath.spec: passed")
end
