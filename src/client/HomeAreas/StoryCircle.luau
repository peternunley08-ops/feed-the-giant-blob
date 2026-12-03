--!strict
-- Story Circle (issue #337): the oldest blob tells stories by the campfire.
-- Prompt: "Hear a story" (Yum); the fire flares and the listeners bounce.

local AreaKit = require(script.Parent.Parent.AreaKit)

local EMBER = Color3.fromRGB(255, 140, 50)
local FLAME = Color3.fromRGB(255, 210, 80)
local LOG = Color3.fromRGB(120, 80, 50)
local STONE = Color3.fromRGB(150, 150, 160)
local FIRE = Vector3.new(0, 0, 3)
local LISTENERS = {
	Color3.fromRGB(150, 230, 140),
	Color3.fromRGB(255, 140, 190),
	Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(255, 220, 120),
}

return function(kit: AreaKit.Kit)
	kit.floor(Color3.fromRGB(205, 175, 130), Enum.Material.Ground)
	-- Fire pit: stone ring, crossed logs, flames.
	kit.cyl(0.6, 5, CFrame.new(FIRE), STONE, Enum.Material.Slate)
	for _, yaw in { 0.5, -0.5 } do
		kit.cyl(
			3.6,
			0.7,
			CFrame.new(FIRE + Vector3.new(0, 0.8, 0))
				* CFrame.Angles(0, yaw, math.pi / 2)
				* CFrame.new(0, -1.8, 0),
			LOG
		)
	end
	local party: { Part } = {
		kit.ball(
			Vector3.new(2.4, 3, 2.4),
			CFrame.new(FIRE + Vector3.new(0, 2, 0)),
			EMBER,
			Enum.Material.Neon
		),
		kit.ball(
			Vector3.new(1.4, 2, 1.4),
			CFrame.new(FIRE + Vector3.new(0, 3, 0)),
			FLAME,
			Enum.Material.Neon
		),
	}
	-- Log seats in a ring with listeners; the storyteller sits on the far side.
	for i, color in LISTENERS do
		local a = math.rad(200 + i * 28)
		local at = FIRE + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9)
		kit.cyl(1.2, 3.4, CFrame.new(at), LOG)
		for _, part in
			kit.blob(
				CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, -a + math.pi / 2, 0),
				2.4,
				color
			)
		do
			table.insert(party, part)
		end
	end
	local elder = FIRE + Vector3.new(0, 0, 8)
	kit.cyl(1.4, 4, CFrame.new(elder), LOG)
	for _, part in
		kit.blob(CFrame.new(elder + Vector3.new(0, 1.4, 0)), 3.4, Color3.fromRGB(190, 170, 240))
	do
		table.insert(party, part)
	end
	table.insert(
		party,
		kit.ball(
			Vector3.new(2, 1.4, 1),
			CFrame.new(elder + Vector3.new(0, 2.2, -1.6)),
			Color3.new(1, 1, 1)
		)
	)
	kit.sign(CFrame.new(-8, 0, -12))
	kit.onUse(function()
		kit.hop(party, 0.6)
	end)
end
