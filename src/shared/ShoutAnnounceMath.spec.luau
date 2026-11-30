--!strict
--[[
Run from the Studio command bar:

	require(game.ReplicatedStorage.Shared["ShoutAnnounceMath.spec"])()
]]

local ShoutAnnounceMath = require(script.Parent.ShoutAnnounceMath)

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "server shout cooldown",
		run = function()
			eq(ShoutAnnounceMath.MayAnnounce(nil, 10, 30), true, "first shout")
			eq(ShoutAnnounceMath.MayAnnounce(10, 20, 30), false, "inside cooldown")
			eq(ShoutAnnounceMath.MayAnnounce(10, 40, 30), true, "after cooldown")
			eq(ShoutAnnounceMath.MayAnnounce(10, 40, 0), true, "zero cooldown")
		end,
	},
}

return function()
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("ShoutAnnounceMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("ShoutAnnounceMath.spec: %d passed"):format(#CASES))
end
