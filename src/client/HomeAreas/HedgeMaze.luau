--!strict
-- Hedge Maze (issue #337): a tiny maze with a prize blob in the middle.
-- Solid 8-stud hedges (taller than a jump). Enter on the plaza side, the inner gate is at the
-- back, and the prompt at the center is out of reach (> 8 studs) from the outer corridor.

local AreaKit = require(script.Parent.Parent.AreaKit)

local HEDGE = Color3.fromRGB(70, 150, 70)
local GOLD = Color3.fromRGB(255, 205, 70)
local HEIGHT = 8
local OUTER, INNER, GATE = 13.5, 8.5, 4 -- outer corners stay inside the R 20 floor

local function hedge(kit: AreaKit.Kit, size: Vector3, at: Vector3)
	kit.box(
		Vector3.new(size.X, HEIGHT, size.Z),
		CFrame.new(at.X, HEIGHT / 2, at.Z),
		HEDGE,
		Enum.Material.Grass
	).CanCollide =
		true
end

-- A square ring of hedges with a GATE-wide opening in the middle of one side (-1 = -Z, 1 = +Z).
local function ring(kit: AreaKit.Kit, half: number, gateSide: number)
	local full = half * 2 + 1
	local piece = (full - GATE) / 2
	for _, side in { -1, 1 } do
		hedge(kit, Vector3.new(1, 0, full), Vector3.new(side * half, 0, 0))
		if side == gateSide then
			for _, dir in { -1, 1 } do
				hedge(
					kit,
					Vector3.new(piece, 0, 1),
					Vector3.new(dir * (GATE + piece) / 2, 0, side * half)
				)
			end
		else
			hedge(kit, Vector3.new(full, 0, 1), Vector3.new(0, 0, side * half))
		end
	end
end

return function(kit: AreaKit.Kit)
	kit.floor(Color3.fromRGB(215, 200, 160), Enum.Material.Ground)
	ring(kit, OUTER, -1)
	ring(kit, INNER, 1)
	-- Block the short way round so the path circles the inner room.
	hedge(kit, Vector3.new(1, 0, OUTER - INNER - 1), Vector3.new(GATE, 0, -(OUTER + INNER) / 2))
	-- Prize blob on a pedestal in the middle.
	kit.cyl(1.4, 4, CFrame.new(0, 0, 0), Color3.new(1, 1, 1), Enum.Material.Marble)
	local prize = kit.blob(CFrame.new(0, 1.4, 0), 2.8, GOLD)
	table.insert(
		prize,
		kit.ball(Vector3.new(1.6, 0.8, 1.6), CFrame.new(0, 4, 0), Color3.fromRGB(235, 60, 75))
	)
	kit.sign(CFrame.new(-6, 0, -16))
	kit.onUse(function()
		kit.hop(prize, 1)
	end)
end
