--!strict
-- Builders Yard (issue #337): blobs build a tower together, one block at a time.
-- Prompt: "Help stack" (Coins); your tower grows a block (it starts over at the top).

local AreaKit = require(script.Parent.Parent.AreaKit)

local DIRT = Color3.fromRGB(225, 190, 140)
local STEEL = Color3.fromRGB(90, 130, 180)
local HAT = Color3.fromRGB(255, 205, 70)
local BLOCKS = {
	Color3.fromRGB(255, 140, 50),
	Color3.fromRGB(80, 180, 255),
	Color3.fromRGB(235, 60, 75),
	Color3.fromRGB(110, 200, 90),
}
local BLOCK = 2.4
local START, MAX = 3, 8
local STACK = Vector3.new(2, 0, 4)

return function(kit: AreaKit.Kit)
	kit.floor(DIRT, Enum.Material.Ground)
	-- Crane: mast, arm, cable and hook over the stack.
	kit.box(Vector3.new(1.2, 16, 1.2), CFrame.new(-8, 8, 6), STEEL)
	kit.box(Vector3.new(14, 0.8, 0.8), CFrame.new(-2, 16, 6), STEEL)
	kit.box(Vector3.new(0.15, 4, 0.15), CFrame.new(STACK.X, 14, 6), Color3.fromRGB(40, 40, 50))
	kit.box(Vector3.new(1, 1, 1), CFrame.new(STACK.X, 11.8, 6), HAT)

	local stack: { Part } = {}
	local function addBlock()
		local i = #stack + 1
		local at = CFrame.new(STACK + Vector3.new(0, (i - 0.5) * BLOCK, 0))
			* CFrame.Angles(0, i * 0.25, 0)
		table.insert(stack, kit.box(Vector3.one * BLOCK, at, BLOCKS[(i - 1) % #BLOCKS + 1]))
	end
	for _ = 1, START do
		addBlock()
	end
	for i, x in { -6, 0, 6 } do -- loose blocks waiting to be stacked
		kit.box(Vector3.one * 1.8, CFrame.new(x, 0.9, -6), BLOCKS[i])
	end
	local crew: { Part } = {}
	for _, x in { -4, 7 } do -- hard-hat blobs
		local parts = kit.blob(CFrame.new(x, 0, 1), 3, Color3.fromRGB(255, 150, 90))
		table.insert(parts, kit.ball(Vector3.new(2.4, 1, 2.4), CFrame.new(x, 2.7, 1), HAT))
		for _, part in parts do
			table.insert(crew, part)
		end
	end
	kit.sign(CFrame.new(-8, 0, -10))
	kit.onUse(function()
		if #stack >= MAX then
			for i = #stack, START + 1, -1 do
				stack[i]:Destroy()
				stack[i] = nil
			end
		else
			addBlock()
		end
		kit.hop(crew, 0.7)
	end)
end
