--!strict
-- Goo Golf (issue #337): one-hole mini golf with a blob windmill.
-- Prompt: "Putt!" (Coins); the ball rolls into the hole and pops back, the windmill hops.

local TweenService = game:GetService("TweenService")

local AreaKit = require(script.Parent.Parent.AreaKit)
local PopImpact = require(script.Parent.Parent.Dopamine.PopImpact)

local GREEN = Color3.fromRGB(90, 190, 90)
local PUTT = Color3.fromRGB(130, 225, 120)
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(235, 60, 75)
local HOLE = Vector3.new(3, 0, 8)
local TEE = Vector3.new(-4, 0, -1)
local ROLL = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

return function(kit: AreaKit.Kit)
	kit.floor(GREEN, Enum.Material.Grass)
	kit.cyl(0.1, 26, CFrame.new(0, 0, 3), PUTT)
	-- Hole with a flag.
	kit.cyl(0.12, 1.6, CFrame.new(HOLE), Color3.fromRGB(30, 30, 35))
	kit.cyl(6, 0.2, CFrame.new(HOLE), WHITE)
	kit.box(Vector3.new(0.1, 1.4, 2), CFrame.new(HOLE + Vector3.new(0, 5.2, 1)), RED)
	-- Windmill blob with four sails, between tee and hole.
	local mill = kit.blob(CFrame.new(-1, 0, 4), 3.6, Color3.fromRGB(255, 205, 70))
	for i = 0, 3 do
		local sail = CFrame.new(-1, 3.6, 2.2)
			* CFrame.Angles(0, 0, i * math.pi / 2)
			* CFrame.new(0, 1.8, 0)
		table.insert(mill, kit.box(Vector3.new(0.8, 3.2, 0.15), sail, WHITE))
	end
	-- Tee mat and the ball.
	kit.box(
		Vector3.new(2.4, 0.1, 2.4),
		CFrame.new(TEE + Vector3.new(0, 0.12, 0)),
		Color3.fromRGB(60, 140, 60)
	)
	local ball = kit.ball(Vector3.one, CFrame.new(TEE + Vector3.new(0, 0.6, 0)), WHITE)
	local home = ball.CFrame -- world space; the hole is the same local step away
	local sunk = home * CFrame.new(HOLE - TEE - Vector3.new(0, 0.3, 0))
	-- Little bumper rails along two sides.
	for _, x in { -9, 9 } do
		kit.box(Vector3.new(0.6, 0.6, 14), CFrame.new(x, 0.3, 3), WHITE)
	end
	kit.sign(CFrame.new(-8, 0, -10))

	local rolling = false
	kit.onUse(function()
		kit.hop(mill, 0.6)
		if rolling or PopImpact.ReducedMotion() then
			return
		end
		rolling = true
		local roll = TweenService:Create(ball, ROLL, { CFrame = sunk })
		roll:Play()
		roll.Completed:Wait()
		task.wait(0.6)
		ball.CFrame = home
		rolling = false
	end)
end
