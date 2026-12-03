--!strict
-- Lookout Tower (issue #337): climb the solid steps and ring the bell at the top.
-- The prompt sits on the platform (PromptOffset.Y = 12), so you have to climb to reach it.

local AreaKit = require(script.Parent.Parent.AreaKit)

local WOOD = Color3.fromRGB(190, 135, 85)
local DARK_WOOD = Color3.fromRGB(130, 90, 55)
local ROOF = Color3.fromRGB(220, 70, 60)
local GOLD = Color3.fromRGB(255, 205, 70)
local TOP = 12
local STEP_DEPTH = 1.2
local PLATFORM = Vector3.new(0, 0, 6)

local function solid(part: Part): Part
	part.CanCollide = true
	return part
end

return function(kit: AreaKit.Kit)
	kit.floor(Color3.fromRGB(150, 200, 110), Enum.Material.Grass)
	-- Solid steps up the -X side, one stud per step, ending at the platform edge.
	for i = 1, TOP do
		local z = PLATFORM.Z - 0.6 - (TOP - i + 0.5) * STEP_DEPTH
		solid(
			kit.box(
				Vector3.new(3, i, STEP_DEPTH),
				CFrame.new(-5.5, i / 2, z),
				if i % 2 == 0 then WOOD else DARK_WOOD
			)
		)
	end
	-- Platform on four legs, with rails (open where the steps arrive).
	solid(kit.box(Vector3.new(8, 1, 8), CFrame.new(0, TOP - 0.5, PLATFORM.Z), WOOD))
	for _, corner in
		{
			Vector3.new(-3.5, 0, 2.5),
			Vector3.new(3.5, 0, 2.5),
			Vector3.new(-3.5, 0, 9.5),
			Vector3.new(3.5, 0, 9.5),
		}
	do
		kit.cyl(TOP - 1, 0.8, CFrame.new(corner), DARK_WOOD)
		kit.cyl(6, 0.4, CFrame.new(corner + Vector3.new(0, TOP, 0)), DARK_WOOD)
	end
	solid(kit.box(Vector3.new(0.4, 2, 8), CFrame.new(3.8, TOP + 1, PLATFORM.Z), DARK_WOOD))
	solid(kit.box(Vector3.new(8, 2, 0.4), CFrame.new(0, TOP + 1, PLATFORM.Z + 3.8), DARK_WOOD))
	solid(kit.box(Vector3.new(8, 2, 0.4), CFrame.new(0, TOP + 1, PLATFORM.Z - 3.8), DARK_WOOD))
	solid(kit.box(Vector3.new(0.4, 2, 3), CFrame.new(-3.8, TOP + 1, PLATFORM.Z + 2.5), DARK_WOOD))
	-- Roof and bell.
	kit.box(Vector3.new(9.5, 0.8, 9.5), CFrame.new(0, TOP + 6.4, PLATFORM.Z), ROOF)
	kit.ball(Vector3.new(7, 4, 7), CFrame.new(0, TOP + 7, PLATFORM.Z), ROOF)
	local bell = {
		kit.ball(
			Vector3.new(2.6, 3, 2.6),
			CFrame.new(0, TOP + 4.2, PLATFORM.Z),
			GOLD,
			Enum.Material.Neon
		),
		kit.ball(Vector3.one * 0.7, CFrame.new(0, TOP + 2.8, PLATFORM.Z), DARK_WOOD),
	}
	-- A lookout blob waves from the ground.
	for _, part in kit.blob(CFrame.new(5, 0, -4), 3, Color3.fromRGB(255, 170, 120)) do
		table.insert(bell, part)
	end
	kit.sign(CFrame.new(-8, 0, -12))
	kit.onUse(function()
		kit.hop(bell, 0.6)
	end)
end
