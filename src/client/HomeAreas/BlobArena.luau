--!strict
-- Blob Arena (issue #337): a friendly bump-off ring where no one loses and everyone wobbles.
-- Bumper posts and bleachers are solid. Prompt: "Bang the gong" (Coins).

local AreaKit = require(script.Parent.Parent.AreaKit)

local SAND = Color3.fromRGB(245, 220, 180)
local RED = Color3.fromRGB(235, 60, 75)
local GOLD = Color3.fromRGB(255, 205, 70)
local SEATS = Color3.fromRGB(80, 120, 200)
local RING = 11
local FANS =
	{ Color3.fromRGB(150, 230, 140), Color3.fromRGB(255, 140, 190), Color3.fromRGB(120, 200, 255) }

return function(kit: AreaKit.Kit)
	kit.floor(SAND, Enum.Material.Sand)
	kit.cyl(0.1, RING * 2 + 1, CFrame.new(0, 0, 2), GOLD)
	kit.cyl(0.15, RING * 2 - 1, CFrame.new(0, 0, 2), RED)
	for i = 1, 8 do -- solid bumper posts around the ring
		local a = (i / 8) * math.pi * 2
		local post = kit.cyl(
			2.4,
			2,
			CFrame.new(math.cos(a) * RING, 0, 2 + math.sin(a) * RING),
			if i % 2 == 0 then RED else GOLD
		)
		post.CanCollide = true
	end
	local crowd: { Part } = {}
	for _, wrestler in { { -3, RED }, { 3, Color3.fromRGB(80, 180, 255) } } do
		for _, part in
			kit.blob(CFrame.new(wrestler[1] :: number, 0.15, 2), 3.6, wrestler[2] :: Color3)
		do
			table.insert(crowd, part)
		end
	end
	for tier = 0, 1 do -- solid bleachers behind the ring with fans on top
		local y = 1 + tier
		kit.box(Vector3.new(18, y, 3), CFrame.new(0, y / 2, 16 + tier * 3), SEATS).CanCollide = true
	end
	for i, x in { -5, 0, 5 } do
		for _, part in kit.blob(CFrame.new(x, 2, 19), 2.4, FANS[i]) do
			table.insert(crowd, part)
		end
	end
	-- Gong by the prompt.
	for _, x in { 10, 14 } do
		kit.cyl(6, 0.4, CFrame.new(x, 0, -10), Color3.fromRGB(120, 80, 50))
	end
	kit.box(Vector3.new(4.6, 0.4, 0.4), CFrame.new(12, 6, -10), Color3.fromRGB(120, 80, 50))
	local gong =
		kit.ball(Vector3.new(3.4, 3.4, 0.3), CFrame.new(12, 3.8, -10), GOLD, Enum.Material.Neon)
	table.insert(crowd, gong)
	kit.sign(CFrame.new(-12, 0, -14))
	kit.onUse(function()
		kit.hop(crowd, 0.9)
	end)
end
