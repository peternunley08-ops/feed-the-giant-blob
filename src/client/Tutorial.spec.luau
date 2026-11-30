--!strict
-- Studio command bar during Play: require(game.Players.LocalPlayer.PlayerScripts.Client["Tutorial.spec"])()

local Tutorial = require(script.Parent.Tutorial)

return function()
	assert(Tutorial.Step(0, 20, false) == "Grab", "Lead a new player to the apples")
	assert(Tutorial.Step(0, 20, true) == "Feed", "Walking to the apples switches to the blob")
	assert(Tutorial.Step(1, 20, false) == "Feed", "A valid throw or resumed fill skips the apples")
	assert(
		Tutorial.Step(20, 20, false) == "Pop",
		"A full blob takes priority over picking up apples"
	)
end
