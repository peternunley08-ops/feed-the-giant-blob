--!strict
-- Team Picnic (issue #337): four blobs carry one giant cake, because blobs share everything.
-- Prompt: "Share a snack" (Yum); the carriers bounce the cake.

local AreaKit = require(script.Parent.Parent.AreaKit)

local GRASS = Color3.fromRGB(150, 215, 110)
local SPONGE = Color3.fromRGB(255, 220, 140)
local FROSTING = Color3.fromRGB(255, 180, 210)
local BASKET = Color3.fromRGB(190, 130, 70)
local CARRIERS = {
	Color3.fromRGB(255, 205, 70),
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(255, 140, 190),
	Color3.fromRGB(150, 230, 140),
}
local LIFT = 3.1 -- board height, resting on the carriers' heads

return function(kit: AreaKit.Kit)
	kit.floor(GRASS, Enum.Material.Grass)
	local party: { Part } = {}
	local spots = {
		Vector3.new(-3.2, 0, 2),
		Vector3.new(3.2, 0, 2),
		Vector3.new(-3.2, 0, 8),
		Vector3.new(3.2, 0, 8),
	}
	for i, spot in spots do
		for _, part in kit.blob(CFrame.new(spot), 3.6, CARRIERS[i]) do
			table.insert(party, part)
		end
	end
	table.insert(
		party,
		kit.box(Vector3.new(9, 0.4, 9), CFrame.new(0, LIFT + 0.2, 5), Color3.new(1, 1, 1))
	)
	table.insert(party, kit.cyl(2.4, 7, CFrame.new(0, LIFT + 0.4, 5), SPONGE))
	table.insert(party, kit.cyl(2, 5, CFrame.new(0, LIFT + 2.8, 5), FROSTING))
	table.insert(party, kit.cyl(1.6, 3, CFrame.new(0, LIFT + 4.8, 5), SPONGE))
	table.insert(
		party,
		kit.ball(Vector3.one * 1.2, CFrame.new(0, LIFT + 7, 5), Color3.fromRGB(235, 60, 75))
	)

	for i, x in { -8, 8 } do -- two picnic blankets with a basket and a guest
		kit.box(
			Vector3.new(6, 0.1, 5),
			CFrame.new(x, 0.05, -5),
			if i == 1 then Color3.fromRGB(235, 60, 75) else Color3.fromRGB(80, 180, 255)
		)
		kit.box(Vector3.new(1.8, 1.2, 1.2), CFrame.new(x + 1.5, 0.7, -6), BASKET)
		kit.box(Vector3.new(1.8, 0.2, 0.2), CFrame.new(x + 1.5, 1.8, -6), BASKET)
		kit.blob(CFrame.new(x - 1.2, 0.1, -4.6), 2.4, CARRIERS[5 - i])
	end
	kit.sign(CFrame.new(-8, 0, -10))
	kit.onUse(function()
		kit.hop(party, 0.6)
	end)
end
