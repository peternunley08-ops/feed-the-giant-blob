--!strict
-- Blob Nursery (issue #337): new baby blobs nap here before they find a home.
-- Prompt: "Tuck in a baby" (Coins); the babies wiggle.

local AreaKit = require(script.Parent.Parent.AreaKit)

local PINK = Color3.fromRGB(255, 215, 230)
local SKY = Color3.fromRGB(170, 215, 255)
local WOOD = Color3.fromRGB(255, 245, 235)
local BABIES =
	{ Color3.fromRGB(150, 230, 140), Color3.fromRGB(255, 205, 70), Color3.fromRGB(200, 150, 255) }
local TOYS =
	{ Color3.fromRGB(235, 60, 75), Color3.fromRGB(80, 180, 255), Color3.fromRGB(255, 205, 70) }

return function(kit: AreaKit.Kit)
	kit.floor(PINK)
	local babies: { Part } = {}
	for i, x in { -6, 0, 6 } do -- three cribs, each with a sleepy baby blob
		kit.box(Vector3.new(4, 1.2, 3), CFrame.new(x, 0.6, 5), SKY)
		kit.box(Vector3.new(4, 0.4, 3), CFrame.new(x, 1.4, 5), Color3.new(1, 1, 1))
		kit.box(Vector3.new(4.4, 3, 0.3), CFrame.new(x, 1.5, 6.6), WOOD)
		kit.box(Vector3.new(4.4, 2.2, 0.3), CFrame.new(x, 1.1, 3.4), WOOD)
		for _, part in kit.blob(CFrame.new(x, 1.6, 5), 1.7, BABIES[i]) do
			table.insert(babies, part)
		end
	end
	-- Star mobile over the cribs.
	kit.cyl(8, 0.3, CFrame.new(0, 0, 9), WOOD)
	kit.box(Vector3.new(12, 0.25, 0.25), CFrame.new(0, 7.8, 9), WOOD)
	for _, x in { -6, 0, 6 } do
		kit.ball(
			Vector3.one * 0.9,
			CFrame.new(x, 6.6, 9),
			Color3.fromRGB(255, 220, 90),
			Enum.Material.Neon
		)
	end
	for i, color in TOYS do -- toy blocks
		kit.box(
			Vector3.one * 1.4,
			CFrame.new(5 + i * 1.5, 0.7, -5) * CFrame.Angles(0, i * 0.4, 0),
			color
		)
	end
	kit.blob(CFrame.new(-5, 0, -2), 3.4, Color3.fromRGB(255, 160, 200))
	kit.sign(CFrame.new(-8, 0, -10))
	kit.fingerpost()
	kit.shard()
	kit.onUse(function()
		kit.hop(babies, 0.5)
	end)
end
