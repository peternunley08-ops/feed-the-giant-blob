--!strict
-- Splash Pad (issue #337): blobs cool off after a big POP.
-- Prompt: "Splash!" (Coins); the water jets shoot up and the swimmers bob.

local AreaKit = require(script.Parent.Parent.AreaKit)

local TEAL = Color3.fromRGB(70, 200, 200)
local CORAL = Color3.fromRGB(255, 125, 105)
local WATER = Color3.fromRGB(120, 210, 255)
local DECK = Color3.fromRGB(250, 235, 210)
local JETS = 6

return function(kit: AreaKit.Kit)
	kit.floor(DECK, Enum.Material.Concrete)
	kit.cyl(0.2, 24, CFrame.new(0, 0, 2), CORAL)
	kit.cyl(0.25, 22, CFrame.new(0, 0, 2), WATER, Enum.Material.Glass)
	local splash: { Part } = {}
	for i = 1, JETS do -- water jets in a ring
		local a = (i / JETS) * math.pi * 2
		local at = Vector3.new(math.cos(a) * 7, 0, 2 + math.sin(a) * 7)
		kit.cyl(0.4, 1.6, CFrame.new(at), TEAL)
		table.insert(
			splash,
			kit.cyl(3, 0.7, CFrame.new(at + Vector3.new(0, 0.4, 0)), WATER, Enum.Material.Glass)
		)
	end
	-- Center fountain mushroom.
	kit.cyl(3, 1.4, CFrame.new(0, 0, 2), TEAL)
	table.insert(splash, kit.ball(Vector3.new(5, 1.6, 5), CFrame.new(0, 3.4, 2), CORAL))
	-- Swimmers in rubber rings.
	for i, at in { Vector3.new(-4, 0, -2), Vector3.new(4, 0, 6), Vector3.new(-3, 0, 7) } do
		local ring = kit.cyl(
			0.8,
			3.6,
			CFrame.new(at + Vector3.new(0, 0.3, 0)),
			if i == 2 then TEAL else CORAL
		)
		table.insert(splash, ring)
		for _, part in
			kit.blob(CFrame.new(at + Vector3.new(0, 0.2, 0)), 2.4, Color3.fromRGB(255, 220, 120))
		do
			table.insert(splash, part)
		end
	end
	-- Towels and a beach ball on the deck.
	kit.box(Vector3.new(3, 0.1, 5), CFrame.new(11, 0.05, -3), TEAL)
	kit.box(Vector3.new(3, 0.1, 5), CFrame.new(14, 0.05, 1) * CFrame.Angles(0, 0.4, 0), CORAL)
	table.insert(splash, kit.ball(Vector3.one * 1.6, CFrame.new(10, 0.8, 3), Color3.new(1, 1, 1)))
	kit.sign(CFrame.new(-8, 0, -10))
	kit.onUse(function()
		kit.hop(splash, 1)
	end)
end
