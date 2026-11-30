--!strict
-- Run from the Studio command bar:
-- require(game.ReplicatedStorage.Shared["PlotParty.spec"])()

local Bonuses = require(script.Parent.Bonuses)

return function()
	assert(Bonuses.PartyCoinBonus(0) == 0, "No friends")
	assert(Bonuses.PartyCoinBonus(2) == 0, "Below the threshold")
	assert(Bonuses.PartyCoinBonus(3) == 0.05, "At the threshold")
	assert(Bonuses.PartyCoinBonus(4) == 0.05, "The bonus does not increase per friend")
	print("PlotParty.spec: 4 passed")
end
