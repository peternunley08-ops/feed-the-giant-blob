--!strict
-- Star Lookout (issue #337): a sleepy blob counts the stars every night.
-- Prompt: "Peek at the stars" (Coins); the star lamps twinkle and the telescope blob hops.

local AreaKit = require(script.Parent.Parent.AreaKit)

local GRASS = Color3.fromRGB(120, 190, 110)
local INDIGO = Color3.fromRGB(70, 70, 160)
local SILVER = Color3.fromRGB(205, 210, 225)
local STAR = Color3.fromRGB(255, 230, 120)

return function(kit: AreaKit.Kit)
	kit.floor(GRASS, Enum.Material.Grass)
	-- Grassy mound with the telescope on top (the mound is solid so you can stand on it).
	local mound = kit.cyl(1.6, 12, CFrame.new(0, 0, 5), GRASS, Enum.Material.Grass)
	mound.CanCollide = true
	kit.cyl(3, 0.6, CFrame.new(0, 1.6, 5), SILVER, Enum.Material.Metal)
	local tube = kit.cyl(
		7,
		1.6,
		CFrame.new(0, 3.5, 5) * CFrame.Angles(math.rad(-50), 0, 0) * CFrame.new(0, -3.5, 0),
		INDIGO
	)
	local lens = kit.ball(
		Vector3.new(1.8, 1.8, 0.4),
		tube.CFrame * CFrame.new(0, 3.5, 0) * CFrame.Angles(math.rad(90), 0, 0),
		SILVER,
		Enum.Material.Glass
	)
	-- Star lamps around the mound.
	local lamps: { Part } = {}
	for i = 1, 5 do
		local a = math.rad(200 + i * 28)
		local at = Vector3.new(math.cos(a) * 11, 0, 5 + math.sin(a) * -11)
		kit.cyl(4, 0.4, CFrame.new(at), INDIGO)
		table.insert(
			lamps,
			kit.ball(
				Vector3.one * 1.4,
				CFrame.new(at + Vector3.new(0, 4.6, 0)),
				STAR,
				Enum.Material.Neon
			)
		)
	end
	-- Sleepy stargazer blob in a nightcap.
	local gazer = kit.blob(CFrame.new(-3, 1.6, 3), 2.8, Color3.fromRGB(180, 170, 255))
	table.insert(gazer, kit.ball(Vector3.new(2.2, 1.6, 2.2), CFrame.new(-3, 4.2, 3), INDIGO))
	table.insert(gazer, kit.ball(Vector3.one * 0.6, CFrame.new(-3, 5.1, 3), Color3.new(1, 1, 1)))
	table.insert(gazer, tube)
	table.insert(gazer, lens)
	for _, lamp in lamps do
		table.insert(gazer, lamp)
	end
	kit.sign(CFrame.new(-8, 0, -10))
	kit.onUse(function()
		kit.hop(gazer, 0.5)
	end)
end
