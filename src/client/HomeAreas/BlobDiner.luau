--!strict
-- Blob Diner (issue #337): the chef blob never eats alone. Prompt: "Order a snack" (Yum).

local AreaKit = require(script.Parent.Parent.AreaKit)

local CHERRY = Color3.fromRGB(225, 55, 75)
local CREAM = Color3.fromRGB(255, 240, 215)
local BUN = Color3.fromRGB(235, 170, 80)
local PATTY = Color3.fromRGB(120, 70, 45)
local LETTUCE = Color3.fromRGB(110, 200, 90)
local UMBRELLAS = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(120, 200, 255) }
local GUESTS = { Color3.fromRGB(255, 150, 200), Color3.fromRGB(150, 230, 140) }

return function(kit: AreaKit.Kit)
	kit.floor(CREAM)
	kit.box(Vector3.new(12, 3, 2.5), CFrame.new(0, 1.5, 4), CHERRY)
	kit.box(Vector3.new(12.6, 0.4, 3), CFrame.new(0, 3.2, 4), CREAM)
	kit.box(Vector3.new(14, 8, 1), CFrame.new(0, 4, 9), CREAM)
	for i = 0, 4 do -- striped awning
		kit.box(
			Vector3.new(3, 0.5, 5),
			CFrame.new(-6 + i * 3, 8.4, 6.5),
			if i % 2 == 0 then CHERRY else Color3.new(1, 1, 1)
		)
	end
	-- Giant burger on the roof.
	kit.cyl(1, 4, CFrame.new(0, 8.7, 8.5), BUN)
	kit.cyl(0.8, 4.4, CFrame.new(0, 9.7, 8.5), PATTY)
	kit.cyl(0.3, 4.6, CFrame.new(0, 10.5, 8.5), LETTUCE)
	kit.ball(Vector3.new(4.2, 2.2, 4.2), CFrame.new(0, 11.2, 8.5), BUN)

	local chef = kit.blob(CFrame.new(0, 0, 6.5), 4, Color3.fromRGB(255, 180, 120))
	table.insert(chef, kit.cyl(1.4, 2, CFrame.new(0, 3.2, 6.5), Color3.new(1, 1, 1)))
	table.insert(
		chef,
		kit.ball(Vector3.new(2.8, 1.3, 2.8), CFrame.new(0, 4.9, 6.5), Color3.new(1, 1, 1))
	)

	for i, x in { -8, 8 } do -- two tables with umbrellas and a guest blob each
		kit.cyl(2.4, 0.4, CFrame.new(x, 0, -4), CHERRY)
		kit.cyl(0.3, 4, CFrame.new(x, 2.4, -4), CREAM)
		kit.cyl(4, 0.25, CFrame.new(x, 2.7, -4), CREAM)
		kit.ball(Vector3.new(6, 1.4, 6), CFrame.new(x, 6.8, -4), UMBRELLAS[i])
		kit.blob(CFrame.new(x + (if x < 0 then -2.6 else 2.6), 0, -5), 2.6, GUESTS[i])
	end
	kit.sign(CFrame.new(-10, 0, -11))
	kit.onUse(function()
		kit.hop(chef, 1.2)
	end)
end
