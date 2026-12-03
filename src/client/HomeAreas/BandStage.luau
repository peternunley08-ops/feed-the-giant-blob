--!strict
-- Blob Band Stage (issue #337): the blob band plays every POP party. Prompt: "Play the drums".

local AreaKit = require(script.Parent.Parent.AreaKit)

local NIGHT = Color3.fromRGB(40, 45, 90)
local STAGE = Color3.fromRGB(70, 60, 130)
local GOLD = Color3.fromRGB(255, 205, 70)
local DRUM = Color3.fromRGB(235, 60, 75)
local SPEAKER = Color3.fromRGB(35, 30, 45)
local TOP = 1.2 -- stage height

return function(kit: AreaKit.Kit)
	kit.floor(NIGHT)
	kit.box(Vector3.new(14, TOP, 8), CFrame.new(0, TOP / 2, 5), STAGE).CanCollide = true
	kit.box(Vector3.new(14.2, 0.3, 0.3), CFrame.new(0, TOP, 1), GOLD)
	kit.box(Vector3.new(14, 7, 0.6), CFrame.new(0, TOP + 3.5, 9), NIGHT)
	for i = -2, 2 do -- star lights on the backdrop
		kit.ball(
			Vector3.one * 0.9,
			CFrame.new(i * 2.8, TOP + 5 - math.abs(i) * 0.6, 8.6),
			GOLD,
			Enum.Material.Neon
		)
	end
	for _, at in { Vector3.new(-1.6, TOP, 5), Vector3.new(1.6, TOP, 5), Vector3.new(0, TOP, 6.2) } do
		kit.cyl(1.4, 2, CFrame.new(at), DRUM)
	end
	kit.cyl(3, 0.15, CFrame.new(3.4, TOP, 6.4), GOLD)
	kit.cyl(0.1, 2.2, CFrame.new(3.4, TOP + 3, 6.4), GOLD)

	local band: { Part } = kit.blob(CFrame.new(0, TOP, 7.6), 3, Color3.fromRGB(120, 200, 255))
	for _, singer in
		{ { -4.5, Color3.fromRGB(255, 205, 70) }, { 4.5, Color3.fromRGB(255, 140, 190) } }
	do
		for _, part in kit.blob(CFrame.new(singer[1] :: number, TOP, 3.6), 2.6, singer[2] :: Color3) do
			table.insert(band, part)
		end
	end
	for _, x in { -9, 9 } do -- speaker stacks with two cones each
		kit.box(Vector3.new(3, 5, 3), CFrame.new(x, 2.5, 6), SPEAKER)
		for _, y in { 1.4, 3.6 } do
			kit.ball(
				Vector3.new(1.8, 1.8, 0.4),
				CFrame.new(x, y, 4.45),
				Color3.fromRGB(90, 90, 110)
			)
		end
	end
	kit.sign(CFrame.new(-10, 0, -11))
	kit.onUse(function()
		kit.hop(band, 1)
	end)
end
