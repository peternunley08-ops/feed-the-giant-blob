--!strict
-- Slime Lab (issue #337): blob scientists brew new flavours of goo.
-- Prompt: "Mix a potion" (Yum); the vat changes goo color and the scientist hops.

local AreaKit = require(script.Parent.Parent.AreaKit)

local TILE = Color3.fromRGB(235, 240, 235)
local LIME = Color3.fromRGB(150, 230, 80)
local VIOLET = Color3.fromRGB(170, 110, 240)
local STEEL = Color3.fromRGB(170, 180, 195)
local GOO = { LIME, VIOLET, Color3.fromRGB(255, 130, 200), Color3.fromRGB(80, 200, 255) }

return function(kit: AreaKit.Kit)
	kit.floor(TILE, Enum.Material.SmoothPlastic)
	-- Big bubbling vat behind the prompt.
	kit.cyl(4, 8, CFrame.new(0, 0, 7), STEEL, Enum.Material.Metal)
	local goo = kit.cyl(0.4, 7.2, CFrame.new(0, 3.7, 7), LIME, Enum.Material.Neon)
	local bubbles: { Part } = {}
	for i, offset in
		{ Vector3.new(-1.5, 4.4, 6), Vector3.new(1.2, 4.6, 8), Vector3.new(0.3, 4.3, 7.8) }
	do
		table.insert(
			bubbles,
			kit.ball(Vector3.one * (0.8 + i * 0.3), CFrame.new(offset), LIME, Enum.Material.Glass)
		)
	end
	-- Lab bench with flasks.
	kit.box(Vector3.new(10, 3, 2.4), CFrame.new(-6, 1.5, -1), Color3.fromRGB(110, 90, 160))
	for i, x in { -9.5, -7.5, -5.5, -3.5 } do
		kit.cyl(1.2, 0.9, CFrame.new(x, 3, -1), GOO[i], Enum.Material.Glass)
		table.insert(
			bubbles,
			kit.ball(Vector3.one * 1.2, CFrame.new(x, 4.6, -1), GOO[i], Enum.Material.Glass)
		)
	end
	-- Pipes from vat to a tall tube.
	kit.box(Vector3.new(6, 0.6, 0.6), CFrame.new(6, 3.4, 7), STEEL, Enum.Material.Metal)
	kit.cyl(7, 2, CFrame.new(9, 0, 7), VIOLET, Enum.Material.Glass)
	-- Scientist blob with goggles.
	local sci = kit.blob(CFrame.new(5, 0, 0), 3, Color3.fromRGB(200, 240, 170))
	table.insert(
		sci,
		kit.box(
			Vector3.new(2.4, 0.5, 0.3),
			CFrame.new(5, 2.1, -1.4),
			Color3.fromRGB(80, 200, 255),
			Enum.Material.Glass
		)
	)
	for _, bubble in bubbles do
		table.insert(sci, bubble)
	end
	kit.sign(CFrame.new(-8, 0, -10))
	kit.fingerpost()
	kit.shard()

	local mix = 1
	kit.onUse(function()
		mix = mix % #GOO + 1
		goo.Color = GOO[mix]
		kit.hop(sci, 0.6)
	end)
end
