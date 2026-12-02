--!strict
-- Run from the server command bar in Studio:
-- require(game.ServerScriptService.Server["StarterBlob.spec"])()

local StarterBlob = require(script.Parent.StarterBlob)

return function(): number
	local fresh: StarterBlob.StarterState =
		{ StarterBlob = "", LastOnline = 0, Pops = 0, Tier = 1, Mass = 0, BigBangs = 0 }
	assert(StarterBlob.ResolveOnLoad(fresh) == "", "brand-new profile should need a starter pick")
	assert(StarterBlob.TryPick(fresh, "NotALook") == nil, "unknown look id should be rejected")
	assert(StarterBlob.TryPick(fresh, 123) == nil, "non-string look id should be rejected")
	assert(fresh.StarterBlob == "", "rejected pick should not mutate StarterBlob")

	local pickedColor = StarterBlob.TryPick(fresh, "OceanBlue")
	assert(pickedColor ~= nil and fresh.StarterBlob == "OceanBlue", "valid first pick should save")

	assert(StarterBlob.TryPick(fresh, "Lime") == nil, "second pick should be rejected")
	assert(fresh.StarterBlob == "OceanBlue", "second pick should keep the first choice")

	local returning: StarterBlob.StarterState =
		{ StarterBlob = "", LastOnline = 1700000000, Pops = 0, Tier = 1, Mass = 0, BigBangs = 0 }
	assert(
		StarterBlob.ResolveOnLoad(returning) == "Lime",
		"returning profile should keep its old green look (Lime) without showing the picker"
	)
	assert(
		StarterBlob.TryPick(returning, "SunnyYellow") == nil,
		"returning profile should not accept a starter pick"
	)

	print("StarterBlob.spec: 5 passed")
	return 5
end
