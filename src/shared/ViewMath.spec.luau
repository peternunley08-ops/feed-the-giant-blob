--!strict
-- Run in Studio: require(game.ReplicatedStorage.Shared["ViewMath.spec"])()

local ViewMath = require(script.Parent.ViewMath)

return function()
	local at = CFrame.new(10, 5, 20) * CFrame.Angles(0.3, 2, 0)
	-- Is a ball 50 studs away in view, this many degrees to the side (yaw) and up (pitch)?
	local function sees(fov: number, width: number, yaw: number, pitch: number, radius: number)
		local size = Vector2.new(width, 500)
		local view = ViewMath.of({ CFrame = at, FieldOfView = fov, ViewportSize = size } :: any)
		local aim = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
		return ViewMath.sees(view, at * (aim.LookVector * 50), radius)
	end

	-- A square 90 degree view reaches 45 degrees to every side, plus the 10 degree margin.
	for _, side in { -1, 1 } do
		assert(sees(90, 500, 54 * side, 0, 0) and not sees(90, 500, 56 * side, 0, 0), "sides")
		assert(sees(90, 500, 0, 54 * side, 0) and not sees(90, 500, 0, 56 * side, 0), "top, bottom")
		-- 5 degrees past the edge at 50 studs is 4.4 studs out.
		assert(sees(90, 500, 60 * side, 0, 5) and not sees(90, 500, 60 * side, 0, 4), "partly in")
	end
	assert(not sees(90, 500, 180, 0, 40), "behind the camera")
	for yaw = 0, 330, 30 do
		assert(sees(90, 500, yaw, 0, 51), "camera inside the ball, whichever way it looks")
	end
	-- A wide screen shows more to the sides only, and the margin never pushes a very wide view
	-- past 90 degrees, where tan flips sign.
	assert(sees(90, 1000, 70, 0, 0) and not sees(90, 1000, 0, 56, 0), "wide screen")
	assert(sees(120, 2000, 0, 0, 0), "ultra-wide")
end
