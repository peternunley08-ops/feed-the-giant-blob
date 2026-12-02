--!strict
-- Candy Cliffs (issue #321): third coin-gated world past Hillside Lodge.
-- Pastel wafer terraces, striped candy stairs, giant original lollipops and gumdrops.
-- Client-only, 0 ParticleEmitters, 47 parts at most, no per-frame loop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local LodgeMath = require(ReplicatedStorage.Shared.LodgeMath)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local BlobmasParts = require(script.Parent.BlobmasParts)

local CFG = Config.Worlds.CandyCliffs
local Ball, Block, Cylinder = BlobmasParts.Ball, BlobmasParts.Block, BlobmasParts.Cylinder
local UPRIGHT, SNOW, WHITE = BlobmasParts.UPRIGHT, BlobmasParts.SNOW, BlobmasParts.WHITE

local TIER_COLORS = {
	Color3.fromRGB(255, 148, 196), -- strawberry wafer
	Color3.fromRGB(132, 234, 196), -- mint cream
	Color3.fromRGB(255, 240, 212), -- vanilla frosting
}
local GLAZE = Color3.fromRGB(255, 178, 216)
local STEP_A = Color3.fromRGB(255, 232, 136) -- lemon cream
local STEP_B = Color3.fromRGB(138, 216, 255) -- cotton-candy sky
local RAIL = Color3.fromRGB(255, 128, 178)
local WAFER = Color3.fromRGB(238, 196, 134)
local STAR_GLOW = Color3.fromRGB(255, 224, 110)

local LOLLIPOPS = {
	{
		x = -8.2,
		z = 6.4,
		h = 9.5,
		r = 4.6,
		yaw = math.rad(28),
		outer = Color3.fromRGB(255, 112, 168),
		inner = WHITE,
	},
	{
		x = 0,
		z = 9.8,
		h = 11.2,
		r = 5.4,
		yaw = 0,
		outer = Color3.fromRGB(112, 224, 190),
		inner = STEP_A,
	},
	{
		x = 8.2,
		z = 6.4,
		h = 9.5,
		r = 4.6,
		yaw = math.rad(-28),
		outer = Color3.fromRGB(186, 142, 255),
		inner = WHITE,
	},
}
local GUMDROPS = {
	{ x = -9.4, z = -3.8, size = Vector3.new(3.4, 2.8, 3.4), color = STEP_A },
	{ x = 9.4, z = -3.8, size = Vector3.new(3.4, 2.8, 3.4), color = STEP_B },
	{ x = -8.6, z = 1.6, size = Vector3.new(2.8, 2.3, 2.8), color = Color3.fromRGB(255, 152, 128) },
	{ x = 8.6, z = 1.6, size = Vector3.new(2.8, 2.3, 2.8), color = Color3.fromRGB(186, 142, 255) },
}

local CandyCliffs = {}

function CandyCliffs.covers(p: Vector3): boolean
	return LodgeMath.covers(p, CFG)
end

function CandyCliffs.build(parentFolder: Folder, ground: Instance?)
	local holiday = WorldMath.Style() == "holiday"
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "CandyCliffs", parentFolder

	local surfaces: { Instance } = { workspace.Terrain }
	if ground then
		table.insert(surfaces, ground)
	end
	local rawBase = LodgeMath.baseCFrame(CFG)
	local baseY, skirt =
		GroundSnap.fit(GroundSnap.sample(LodgeMath.groundSamplePoints(rawBase, CFG), surfaces))
	local base = rawBase + Vector3.new(0, baseY, 0)
	local summit = base * CFrame.new(0, CFG.HillHeight, 0)
	local B = BlobmasParts.makeBuilder(folder)

	-- Stepped pastel cliff terraces (plus optional holiday frost rim on each ledge).
	local tierCount = #CFG.HillRadii
	local tierH = CFG.HillHeight / tierCount
	for i, radius in CFG.HillRadii do
		local y = (i - 1) * tierH
		local h = tierH + (if i == 1 then skirt else 0)
		local tier = B.disc(
			base,
			y - (if i == 1 then skirt else 0),
			h,
			radius * 2,
			TIER_COLORS[i] or TIER_COLORS[#TIER_COLORS]
		)
		tier.CanCollide = true
		if holiday then
			B.disc(base, y + tierH - 0.25, 0.3, radius * 2.02, SNOW, Enum.Material.Snow)
		end
	end
	local deck = B.disc(summit, -0.05, 0.35, 24.4, GLAZE)
	deck.CanCollide = true

	-- Walkable pastel candy stairs + solid handrails.
	for _, step in LodgeMath.stairSteps(CFG) do
		local h = step.topY + skirt -- reach down to the ground so no step floats
		local body = B.part(
			Block,
			Vector3.new(CFG.StairWidth, h, step.depth + 0.2),
			base * CFrame.new(0, step.topY - h / 2, step.z),
			if step.isRed then STEP_A else STEP_B
		)
		body.CanCollide = true
	end
	local startPos = Vector3.new(0, 2.5, CFG.StairStartZ)
	local endPos = Vector3.new(0, CFG.HillHeight + 2.5, CFG.StairEndZ)
	local railLen = (endPos - startPos).Magnitude
	for _, side in { -1, 1 } do
		local rx = side * (CFG.StairWidth / 2 + 0.25)
		local off = Vector3.new(rx, 0, 0)
		local rail = B.part(
			Block,
			Vector3.new(0.45, 0.45, railLen + 0.1),
			base * CFrame.lookAt((startPos + endPos) / 2 + off, endPos + off),
			RAIL
		)
		rail.CanCollide = true
		for _, t in { 0, 1 } do
			local z = CFG.StairStartZ + (CFG.StairEndZ - CFG.StairStartZ) * t
			local y = CFG.HillHeight * t
			B.part(
				Cylinder,
				Vector3.new(2.8, 0.48, 0.48),
				base * CFrame.new(rx, y + 1.4, z) * UPRIGHT,
				WHITE
			)
			B.bulb(base * CFrame.new(rx, y + 3.0, z), STAR_GLOW, 0.9)
		end
	end

	-- Summit centerpiece (wafer plinth + glowing candy orb), giant lollipops and gumdrops.
	local plinth = B.disc(summit * CFrame.new(0, 0.3, 2.2), 0, 1.1, 5.6, WAFER)
	plinth.CanCollide = true
	B.disc(summit * CFrame.new(0, 1.4, 2.2), 0, 4.2, 1.5, RAIL)
	B.bulb(summit * CFrame.new(0, 6.7, 2.2), STAR_GLOW, 2.6)

	for _, pop in LOLLIPOPS do
		local at = summit * CFrame.new(pop.x, 0.3, pop.z) * CFrame.Angles(0, pop.yaw, 0)
		B.disc(at, 0, pop.h, 0.55, WHITE)
		local head = at * CFrame.new(0, pop.h + pop.r * 0.42, 0) * CFrame.Angles(0, math.rad(90), 0)
		B.part(Cylinder, Vector3.new(0.85, pop.r, pop.r), head, pop.outer)
		B.part(Cylinder, Vector3.new(0.95, pop.r * 0.54, pop.r * 0.54), head, pop.inner)
	end
	for _, drop in GUMDROPS do
		B.part(
			Ball,
			drop.size,
			summit * CFrame.new(drop.x, 0.3 + drop.size.Y * 0.36, drop.z),
			drop.color
		)
	end
end

return table.freeze(CandyCliffs)
