--!strict
-- Studio command bar:
-- require(game.ReplicatedStorage.Shared["BlobAnimState.spec"])()

local BlobAnimState = require(script.Parent.BlobAnimState)

return function()
	-- Pick(celebrating, sinceBite, biteCloseSeconds, satisfiedSeconds, foodOpen)
	local function check(expected: string, ...: any)
		local got = BlobAnimState.Pick(...)
		assert(got == expected, string.format("expected %s, got %s", expected, got))
	end

	check("Idle", false, 99, 0.2, 2, 0)
	check("Anticipate", false, 99, 0.2, 2, 0.4)
	check("Bite", false, 0.1, 0.2, 2, 0.4) -- the chomp wins over incoming food
	check("Satisfied", false, 1, 0.2, 2, 0) -- after the snap, the smile lingers
	check("Anticipate", false, 1, 0.2, 2, 0.4) -- new food beats the smile
	check("Celebrate", true, 0.1, 0.2, 2, 0.4) -- the party beats everything
	check("Idle", false, 2, 0.2, 2, 0) -- smile ends exactly at satisfiedSeconds

	print("BlobAnimState.spec: 7 passed")
end
