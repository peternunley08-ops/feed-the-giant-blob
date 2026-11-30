--!strict
--[[
Tests for GloopSquad (post-launch idea #23). No test runner is installed, so run this from
the Studio command bar:

	require(game.ReplicatedStorage.Shared["GloopSquad.spec"])()

It prints "GloopSquad.spec: N passed" or errors on the first failure. Nothing requires it in
game code.
]]

local GloopSquad = require(script.Parent.GloopSquad)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local ME = 1
local ROWS: { GloopSquad.Row } = {
	{ n = "Ana", u = 2, p = 40 },
	{ n = "Me", u = ME, p = 25 },
	{ n = "Stranger", u = 3, p = 20 },
	{ n = "Bo", u = 4, p = 10 },
	{ n = "Cy", u = 5, p = 5 },
}
local FRIENDS: { [number]: boolean } = { [ME] = true, [2] = true, [4] = true, [5] = true }

local function isFriend(userId: number): boolean
	return FRIENDS[userId] == true
end

local function nobody(_userId: number): boolean
	return false
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "bad json",
		run = function()
			for _, raw in { "", "{", "not json", "42", '"x"', "null", "[1,2]", "{}" } do
				eq(#GloopSquad.ParseTop(raw), 0, "bad json " .. raw)
			end
			eq(#GloopSquad.ParseTop(nil), 0, "missing attribute")
			eq(#GloopSquad.ParseTop(7), 0, "wrong attribute type")
			local mixed =
				GloopSquad.ParseTop('[{"n":"Ana","u":2,"p":40},{"n":5,"u":3,"p":1},{"u":4}]')
			eq(#mixed, 1, "keeps only the valid row")
			eq(mixed[1].n, "Ana", "valid row name")
		end,
	},
	{
		name = "friends then you",
		run = function()
			local rows = GloopSquad.ParseTop(
				'[{"n":"Ana","u":2,"p":40},{"n":"Me","u":1,"p":25},{"n":"Zed","u":3,"p":20}]'
			)
			local squad = GloopSquad.Build(rows, isFriend, ME, 250, 1000, 3)
			eq(#squad, 2, "one friend plus you")
			eq(squad[1].name, "Ana", "friend first")
			eq(squad[1].percent, 40, "friend percent")
			eq(squad[2].isYou, true, "you last")
			eq(squad[2].percent, 25, "your percent")
		end,
	},
	{
		name = "no friends hides the chip",
		run = function()
			eq(#GloopSquad.Build(ROWS, nobody, ME, 500, 1000, 3), 0, "no friends")
			eq(#GloopSquad.Build({}, isFriend, ME, 500, 1000, 3), 0, "empty list")
			-- Only you in the list, even if you count as your own friend.
			eq(#GloopSquad.Build({ ROWS[2] }, isFriend, ME, 500, 1000, 3), 0, "only you")
		end,
	},
	{
		name = "total of 0",
		run = function()
			local squad = GloopSquad.Build({ ROWS[1] }, isFriend, ME, 5, 0, 3)
			eq(#squad, 2, "friend still shown")
			eq(squad[2].percent, 0, "no goal is 0%")
		end,
	},
	{
		name = "cap, duplicates and clamping",
		run = function()
			local squad = GloopSquad.Build(ROWS, isFriend, ME, 0, 1000, 2)
			eq(#squad, 3, "two friends plus you")
			eq(squad[2].name, "Bo", "skips the stranger")
			local odd = GloopSquad.Build({
				{ n = "Ana", u = 2, p = 140 },
				{ n = "Ana again", u = 2, p = 5 },
				{ n = "Bo", u = 4, p = -3 },
			}, isFriend, ME, 0, 1000, 3)
			eq(#odd, 3, "duplicate user id once")
			eq(odd[1].percent, 100, "clamped high")
			eq(odd[2].percent, 0, "clamped low")
		end,
	},
}

return function(): number
	for _, case in CASES do
		local ok, err = pcall(case.run)
		if not ok then
			error(("GloopSquad.spec failed in %q: %s"):format(case.name, tostring(err)), 0)
		end
	end
	print(("GloopSquad.spec: %d passed"):format(#CASES))
	return #CASES
end
