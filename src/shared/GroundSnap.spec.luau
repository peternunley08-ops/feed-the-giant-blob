--!strict
--[[
Tests for GroundSnap (issue #208). Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["GroundSnap.spec"])()
]]

local GroundSnap = require(script.Parent.GroundSnap)

local function fail(msg: string)
	error("GroundSnap.spec: " .. msg, 2)
end

local function check(
	name: string,
	heights: { number },
	wantBase: number,
	wantSkirt: number,
	eps: number?
)
	local base, skirt = GroundSnap.fit(heights, eps)
	if math.abs(base - wantBase) > 1e-6 or math.abs(skirt - wantSkirt) > 1e-6 then
		fail(
			("%s: got (%.4f, %.4f), expected (%.4f, %.4f)"):format(
				name,
				base,
				skirt,
				wantBase,
				wantSkirt
			)
		)
	end
end

local function run()
	check("flat at zero", { 0, 0, 0, 0, 0 }, 0, 0)
	check("flat elevated", { 5, 5, 5, 5, 5 }, 5, 0)
	check("below epsilon jitter", { 2, 2.02, 1.99, 2, 2 }, 2.02, 0)
	check("slope", { 0, 0, 4, 4, 2 }, 4, 4)
	check("one low corner", { 3, 3, 3, -1, 3 }, 3, 4)
	check("empty list", {}, 0, 0)
	print("GroundSnap.spec: 6 cases OK")
end

return run
