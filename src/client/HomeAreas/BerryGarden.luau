--!strict
-- Berry Garden (issue #337): blobs grow the giant berries they throw at the Gloop.
-- Prompt: "Pick a berry" (Yum); the berries and the gardener hop.

local AreaKit = require(script.Parent.Parent.AreaKit)

local SOIL = Color3.fromRGB(150, 105, 70)
local WOOD = Color3.fromRGB(190, 135, 85)
local LEAF = Color3.fromRGB(90, 180, 80)
local BERRIES = {
	Color3.fromRGB(140, 70, 200),
	Color3.fromRGB(230, 50, 80),
	Color3.fromRGB(70, 110, 230),
}

return function(kit: AreaKit.Kit)
	kit.floor(Color3.fromRGB(130, 190, 100), Enum.Material.Grass)
	local hoppers: { Part } = {}
	for i, x in { -7, 0, 7 } do -- raised beds, one berry kind each
		kit.box(Vector3.new(5, 1.4, 9), CFrame.new(x, 0.7, 5), WOOD)
		kit.box(Vector3.new(4.4, 0.2, 8.4), CFrame.new(x, 1.45, 5), SOIL, Enum.Material.Ground)
		for _, z in { 2.5, 7.5 } do
			table.insert(hoppers, kit.ball(Vector3.one * 2.6, CFrame.new(x, 2.9, z), BERRIES[i]))
			table.insert(
				hoppers,
				kit.ball(Vector3.new(1.4, 0.4, 1.4), CFrame.new(x, 4.25, z), LEAF)
			)
		end
	end
	-- Gardener blob in a straw hat, with a watering can.
	for _, part in kit.blob(CFrame.new(5, 0, -3), 3, Color3.fromRGB(255, 200, 150)) do
		table.insert(hoppers, part)
	end
	table.insert(hoppers, kit.cyl(0.3, 4, CFrame.new(5, 2.6, -3), Color3.fromRGB(240, 210, 120)))
	table.insert(
		hoppers,
		kit.ball(Vector3.new(2, 1.4, 2), CFrame.new(5, 3.1, -3), Color3.fromRGB(240, 210, 120))
	)
	kit.cyl(1.6, 1.4, CFrame.new(2, 0, -4), Color3.fromRGB(80, 170, 220))
	kit.box(
		Vector3.new(1.4, 0.3, 0.3),
		CFrame.new(1, 1.2, -4) * CFrame.Angles(0, 0, 0.5),
		Color3.fromRGB(80, 170, 220)
	)
	kit.sign(CFrame.new(-8, 0, -10))
	kit.onUse(function()
		kit.hop(hoppers, 0.7)
	end)
end
