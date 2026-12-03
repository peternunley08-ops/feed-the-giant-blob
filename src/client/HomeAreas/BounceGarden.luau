--!strict
-- Bounce Garden (issue #337): jelly mushrooms the blobs planted to bounce higher. The caps are
-- solid steps, so players can hop from one to the next. Prompt: "Smell the flowers" (Coins).

local AreaKit = require(script.Parent.Parent.AreaKit)

local MINT = Color3.fromRGB(170, 235, 200)
local STEM = Color3.fromRGB(250, 245, 235)
local CAPS = {
	{ Color3.fromRGB(200, 150, 255), Vector3.new(-7, 0, 3), 2 },
	{ Color3.fromRGB(255, 140, 190), Vector3.new(0, 0, 8), 3.5 },
	{ Color3.fromRGB(120, 200, 255), Vector3.new(7, 0, 3), 5 },
}
local PETALS = {
	Color3.fromRGB(255, 205, 70),
	Color3.fromRGB(255, 120, 150),
	Color3.fromRGB(180, 140, 255),
	Color3.fromRGB(255, 160, 80),
	Color3.fromRGB(120, 210, 255),
	Color3.fromRGB(255, 255, 255),
}

return function(kit: AreaKit.Kit)
	kit.floor(MINT, Enum.Material.Grass)
	local bouncy: { Part } = {}
	for _, cap in CAPS do
		local color, at, height = cap[1], CFrame.new(cap[2]), cap[3]
		kit.cyl(height, 1.6, at, STEM)
		local top = kit.ball(Vector3.new(6, 2.4, 6), at * CFrame.new(0, height + 0.6, 0), color)
		top.CanCollide = true -- a step to jump on
		table.insert(bouncy, top)
	end
	for i, color in PETALS do -- a ring of flowers around the prompt
		local a = (i / #PETALS) * math.pi * 2
		local at = CFrame.new(math.cos(a) * 3, 0, math.sin(a) * 3)
		kit.cyl(1.4, 0.25, at, Color3.fromRGB(70, 160, 80))
		table.insert(bouncy, kit.ball(Vector3.one * 1.2, at * CFrame.new(0, 1.7, 0), color))
	end
	for _, x in { -6, 0, 6 } do -- low white fence along the back
		kit.box(Vector3.new(5.6, 1.6, 0.4), CFrame.new(x, 0.8, 12.5), STEM)
	end
	kit.blob(CFrame.new(-4, 0, -5), 3, Color3.fromRGB(200, 150, 255))
	kit.sign(CFrame.new(-8, 0, -10))
	kit.fingerpost()
	kit.shard()
	kit.onUse(function()
		kit.hop(bouncy, 0.8)
	end)
end
