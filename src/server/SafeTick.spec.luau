--!strict
-- Run from the server command bar in Studio:
-- require(game.ServerScriptService.Server["SafeTick.spec"])()

local SafeTick = require(script.Parent.SafeTick)

return function(): number
	local ran = 0
	SafeTick.Run("SafeTickSpec", function()
		ran += 1
	end)
	assert(ran == 1, "tick did not run")

	-- A throwing tick must not propagate (the warn it prints here is expected).
	SafeTick.Run("SafeTickSpec", function()
		error("expected spec error")
	end)

	assert(SafeTick.ShouldWarn("SafeTickSpecA", 100), "first failure should warn")
	assert(not SafeTick.ShouldWarn("SafeTickSpecA", 130), "second failure inside 60 s warned")
	assert(SafeTick.ShouldWarn("SafeTickSpecB", 130), "another loop should warn on its own")
	assert(SafeTick.ShouldWarn("SafeTickSpecA", 161), "warn did not return after 60 s")

	print("SafeTick.spec: 4 passed")
	return 4
end
