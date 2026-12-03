--!strict
-- Studio command bar: require(game.Players.LocalPlayer.PlayerScripts.Client["AreaKit.spec"])()

local AreaKit = require(script.Parent.AreaKit)

return function()
	local hubs = { "GooFountain", "BounceGarden" }
	assert(AreaKit.AllLit({}, hubs) == false, "none lit is not all lit")
	assert(AreaKit.AllLit({ GooFountain = true }, hubs) == false, "some lit is not all lit")
	assert(
		AreaKit.AllLit({ GooFountain = true, BounceGarden = true }, hubs) == true,
		"all lit is all lit"
	)
	print("AreaKit.spec passed")
end
