--!strict
-- Goo Fountain (issue #337): make a wish and the fountain burps a goo bubble back.
-- Prompt: "Make a wish" (Coins).

local AreaKit = require(script.Parent.Parent.AreaKit)

local AQUA = Color3.fromRGB(200, 240, 245)
local STONE = Color3.fromRGB(240, 240, 235)
local GOO = Color3.fromRGB(90, 220, 230)
local GOLD = Color3.fromRGB(255, 205, 70)

return function(kit: AreaKit.Kit)
	kit.floor(AQUA)
	-- Goo sits a hair above each stone bowl, so only the stone rim shows around it.
	kit.cyl(1.6, 12, CFrame.new(0, 0, 2), STONE)
	kit.cyl(1.65, 10.6, CFrame.new(0, 0, 2), GOO, Enum.Material.Glass)
	kit.cyl(4, 1.4, CFrame.new(0, 1.6, 2), STONE)
	kit.cyl(0.6, 6, CFrame.new(0, 4, 2), STONE)
	kit.cyl(0.65, 5, CFrame.new(0, 4, 2), GOO, Enum.Material.Glass)
	kit.cyl(2, 0.8, CFrame.new(0, 4.6, 2), STONE)
	kit.cyl(0.5, 3, CFrame.new(0, 6.6, 2), STONE)
	local bubble = kit.ball(Vector3.one * 1.8, CFrame.new(0, 7.8, 2), GOO, Enum.Material.Neon)
	local wishes = { bubble }
	for i = 1, 3 do -- wish coins in the bottom bowl
		local a = i * 2.1
		local coin = kit.cyl(
			0.15,
			0.9,
			CFrame.new(math.cos(a) * 3.6, 1.66, 2 + math.sin(a) * 3.6),
			GOLD,
			Enum.Material.Neon
		)
		table.insert(wishes, coin)
	end
	kit.blob(CFrame.new(5, 0, -6), 2.8, Color3.fromRGB(120, 200, 255))
	for _, x in { -10, 10 } do -- benches
		kit.box(Vector3.new(1.6, 1, 5), CFrame.new(x, 0.5, 2), Color3.fromRGB(190, 130, 70))
	end
	kit.sign(CFrame.new(-8, 0, -10))
	kit.fingerpost()
	kit.shard()
	kit.onUse(function()
		kit.hop(wishes, 2)
	end)
end
