--!strict
-- Map structures (issue #394): stone, brass and timber detail around the live map, built on each
-- client all year. Cosmetic only: every part comes from BlobmasParts (no collide, no query, no
-- shadow), so nothing here blocks a path, a plot, the POP button, a spawn or a throw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapStructuresLayout = require(ReplicatedStorage.Shared.MapStructuresLayout)
local BlobmasParts = require(script.Parent.BlobmasParts)

local cfg = Config.MapStructures
local Block = Enum.PartType.Block
local Cobble, Wood, Concrete =
	Enum.Material.Cobblestone, Enum.Material.WoodPlanks, Enum.Material.Concrete

local STONE_LIGHT = Color3.fromRGB(234, 229, 220)
local STONE_MID = Color3.fromRGB(186, 180, 174)
local STONE_DARK = Color3.fromRGB(118, 114, 122)
local MARBLE = Color3.fromRGB(252, 246, 234)
local BRASS = Color3.fromRGB(236, 186, 74)
local TIMBER = Color3.fromRGB(132, 86, 52)
local CORAL = Color3.fromRGB(255, 126, 108)
local LAMP_GLOW = Color3.fromRGB(255, 232, 168)

local PLAZA_FLOOR_TOP = 1.05 -- Map.Plaza.Floor top
local SPOKE_START, SPOKE_LENGTH = 34, 86 -- Map.Paths run from r 34 to r 120

type Builder = BlobmasParts.Builder

-- Blob Plaza: two low stone steps outside the coral ring and a gold rune band in the floor.
local function plaza(b: Builder)
	local base = CFrame.identity
	local outer, inner = cfg.PlazaStepRadii[1], cfg.PlazaStepRadii[2]
	b.disc(base, 0, 0.3, outer * 2, STONE_MID, Cobble)
	b.disc(base, 0, 0.6, inner * 2, STONE_LIGHT, Cobble)
	local r = cfg.RuneRingRadius
	b.disc(base, PLAZA_FLOOR_TOP, 0.1, (r + 0.6) * 2, BRASS, Enum.Material.Neon)
	b.disc(base, PLAZA_FLOOR_TOP, 0.12, (r - 0.6) * 2, MARBLE, Enum.Material.Marble)
end

-- One spoke: dark curbs along both edges and a timber-and-brass gate with two lanterns.
local function spoke(b: Builder, k: number)
	local frame = MapStructuresLayout.spokeFrame(k)
	local mid = -(SPOKE_START + SPOKE_LENGTH / 2)
	for _, side in { -1, 1 } do
		local curb = frame * CFrame.new(side * cfg.CurbOffset, 0.25, mid)
		b.part(Block, Vector3.new(0.8, 0.5, SPOKE_LENGTH), curb, STONE_DARK, Concrete)
	end

	local h, hw = cfg.ArchHeight, cfg.ArchHalfWidth
	local gate = frame * CFrame.new(0, 0, -cfg.ArchRing)
	for _, side in { -1, 1 } do
		b.part(
			Block,
			Vector3.new(1.6, h, 1.6),
			gate * CFrame.new(side * hw, h / 2, 0),
			TIMBER,
			Wood
		)
		b.part(
			Block,
			Vector3.new(2.2, 0.6, 2.2),
			gate * CFrame.new(side * hw, h + 0.3, 0),
			BRASS,
			Enum.Material.Metal
		)
		b.bulb(gate * CFrame.new(side * hw, h + 1.4, 0), LAMP_GLOW, 1.4)
	end
	-- Beam is deeper than the 1.6 posts so their front faces never share a plane (z-fighting).
	local beam =
		b.part(Block, Vector3.new(hw * 2 + 3, 1.4, 2), gate * CFrame.new(0, h - 1, 0), CORAL)
	b.part(
		Block,
		Vector3.new(hw * 2 + 1, 0.5, 1.8),
		gate * CFrame.new(0, h - 2, 0),
		BRASS,
		Enum.Material.Metal
	)

	-- One light per gate, no shadows: phones pay for every PointLight under Future lighting.
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = LAMP_GLOW, 16, 1, false
	light.Parent = beam
end

local folder = Instance.new("Folder")
folder.Name = "MapStructures"
folder.Parent = workspace
local b = BlobmasParts.makeBuilder(folder)

plaza(b)
for k = 1, cfg.Spokes do
	spoke(b, k)
end
