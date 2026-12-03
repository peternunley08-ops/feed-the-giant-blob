--!strict
-- Paint Splat Wall (issue #337): blobs paint the wall a new color every day.
-- Prompt: "Splat paint" (Coins); a panel on the wall changes color for you.

local AreaKit = require(script.Parent.Parent.AreaKit)

local PAINTS = {
	Color3.fromRGB(235, 60, 75),
	Color3.fromRGB(255, 140, 50),
	Color3.fromRGB(255, 205, 70),
	Color3.fromRGB(110, 200, 90),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(180, 120, 255),
	Color3.fromRGB(255, 130, 200),
}

return function(kit: AreaKit.Kit)
	kit.floor(Color3.fromRGB(245, 245, 250))
	kit.box(Vector3.new(13.4, 10.4, 0.6), CFrame.new(0, 5.2, 7), Color3.new(1, 1, 1))
	local panels: { Part } = {}
	for row = 0, 2 do
		for col = 0, 3 do
			local color = PAINTS[(row * 4 + col) % #PAINTS + 1]
			local panel = kit.box(
				Vector3.new(3, 3, 0.3),
				CFrame.new(-4.65 + col * 3.1, 2 + row * 3.1, 6.6),
				color
			)
			table.insert(panels, panel)
		end
	end
	for i, x in { -5, -2, 4 } do -- paint buckets with a splat in front of each
		kit.cyl(1.6, 1.6, CFrame.new(x, 0, 3.5), PAINTS[i * 2])
		kit.cyl(0.05, 2.6, CFrame.new(x + 0.6, 0, 1.2), PAINTS[i * 2])
	end
	local painter = kit.blob(CFrame.new(5, 0, 0), 3, Color3.fromRGB(255, 205, 70))
	kit.sign(CFrame.new(-8, 0, -10))

	local rng = Random.new()
	kit.onUse(function()
		local panel = panels[rng:NextInteger(1, #panels)]
		panel.Color = PAINTS[rng:NextInteger(1, #PAINTS)]
		kit.hop(painter, 0.8)
	end)
end
