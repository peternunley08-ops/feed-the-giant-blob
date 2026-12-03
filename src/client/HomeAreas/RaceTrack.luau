--!strict
-- Blob Race Track (issue #337): run from the start arch to the finish arch around the track.
-- Prompts: "Start race" (server stamps the time), then "Finish!" (Coins if the run time counts).

local AreaKit = require(script.Parent.Parent.AreaKit)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local GRASS = Color3.fromRGB(120, 195, 105)
local TRACK = Color3.fromRGB(205, 110, 90)
local LANE = Color3.new(1, 1, 1)
local POST = Color3.fromRGB(70, 80, 100)
local DARK = Color3.fromRGB(30, 30, 35)
local INNER, OUTER = 11, 20

local function arch(kit: AreaKit.Kit, x: number, checkered: boolean, color: Color3): { Part }
	local parts: { Part } = {}
	for _, dx in { -(OUTER - INNER) / 2, (OUTER - INNER) / 2 } do
		table.insert(parts, kit.cyl(7, 0.8, CFrame.new(x + dx, 0, 0), POST))
	end
	local span = OUTER - INNER + 1
	if checkered then
		for i = 0, 7 do
			local cx = x - span / 2 + (i + 0.5) * span / 8
			table.insert(
				parts,
				kit.box(
					Vector3.new(span / 8, 1.4, 0.4),
					CFrame.new(cx, 7.4, 0),
					if i % 2 == 0 then DARK else LANE
				)
			)
		end
	else
		table.insert(parts, kit.box(Vector3.new(span, 1.4, 0.4), CFrame.new(x, 7.4, 0), color))
	end
	return parts
end

return function(kit: AreaKit.Kit)
	kit.floor(GRASS, Enum.Material.Grass)
	kit.cyl(0.1, OUTER * 2, CFrame.new(0, 0, 0), TRACK)
	kit.cyl(0.15, OUTER + INNER, CFrame.new(0, 0, 0), LANE)
	kit.cyl(0.2, OUTER + INNER - 0.6, CFrame.new(0, 0, 0), TRACK)
	kit.cyl(0.25, INNER * 2, CFrame.new(0, 0, 0), GRASS, Enum.Material.Grass)
	local startX = Config.HomeAreas.Race.StartOffset.X
	local cheer: { Part } = {}
	for _, part in arch(kit, startX, false, Color3.fromRGB(110, 200, 90)) do
		table.insert(cheer, part)
	end
	arch(kit, kit.area.PromptOffset.X, true, LANE)
	-- Cheering blobs and a trophy stand in the infield.
	for i, at in { Vector3.new(-3, 0, 4), Vector3.new(3, 0, 4) } do
		local color = if i == 1
			then Color3.fromRGB(255, 140, 190)
			else Color3.fromRGB(120, 200, 255)
		for _, part in kit.blob(CFrame.new(at), 2.6, color) do
			table.insert(cheer, part)
		end
	end
	kit.cyl(1.2, 3, CFrame.new(0, 0, 7), Color3.fromRGB(240, 240, 245))
	table.insert(
		cheer,
		kit.cyl(1.6, 1.2, CFrame.new(0, 1.2, 7), Color3.fromRGB(255, 205, 70), Enum.Material.Neon)
	)
	kit.sign(CFrame.new(0, 0, -4))
	kit.onUse(function()
		kit.hop(cheer, 0.8)
	end)
end
