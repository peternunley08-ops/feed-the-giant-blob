--!strict
-- Baby clothes look (#361): puts a pet's saved outfit on its part. BabyFx calls Tint before
-- LeashPets.dress (so the glow takes the tint) and Wear after it (so clothes fit the final size).
-- Everything is welded to the anchored pet part, so LeashPets moving the pet moves the clothes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BabyDress = require(ReplicatedStorage.Shared.BabyDress)
local Config = require(ReplicatedStorage.Shared.Config)
local WardrobeFx = require(script.Parent.WardrobeFx)

local Dress = Config.BabyDress
local NAME_TAG_HEIGHT = 1.9

local function stick(baby: Part, part: BasePart)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = baby
	weld.Part1 = part
	weld.Parent = part
end

-- One accessory piece. offset is in pet-size units: (1, 1, 1) is the pet's half extents.
local function piece(
	baby: Part,
	shape: Enum.PartType,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	turn: CFrame?
)
	local half = baby.Size / 2
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size * baby.Size.Y
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = baby.CFrame * CFrame.new(offset * half) * (turn or CFrame.identity)
	stick(baby, part)
	part.Parent = baby
end

local FACE_TURN = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis to face forward
local INK = Color3.fromRGB(30, 39, 56)
local PINK = Color3.fromRGB(255, 120, 180)

-- The pet faces -Z (its CFrame looks where it walks); +Z is its back.
local BUILDERS: { [string]: (baby: Part) -> () } = {
	RoundGlasses = function(baby)
		for _, side in { -1, 1 } do
			piece(
				baby,
				Enum.PartType.Cylinder,
				Vector3.new(0.04, 0.22, 0.22),
				Vector3.new(side * 0.38, 0.15, -0.92),
				INK,
				FACE_TURN
			)
		end
	end,
	TinyBow = function(baby)
		for _, side in { -1, 1 } do
			piece(
				baby,
				Enum.PartType.Ball,
				Vector3.new(0.18, 0.18, 0.12),
				Vector3.new(0.45 + side * 0.14, 0.85, -0.3),
				PINK
			)
		end
	end,
	PuffWings = function(baby)
		for _, side in { -1, 1 } do
			piece(
				baby,
				Enum.PartType.Ball,
				Vector3.new(0.1, 0.4, 0.3),
				Vector3.new(side * 0.75, 0.2, 0.7),
				Color3.new(1, 1, 1)
			)
		end
	end,
	HeroCape = function(baby)
		piece(
			baby,
			Enum.PartType.Block,
			Vector3.new(0.7, 0.6, 0.04),
			Vector3.new(0, -0.1, 1.02),
			Color3.fromRGB(230, 70, 90)
		)
	end,
	SnackPack = function(baby)
		piece(
			baby,
			Enum.PartType.Block,
			Vector3.new(0.45, 0.4, 0.22),
			Vector3.new(0, 0, 1.05),
			Color3.fromRGB(170, 120, 80)
		)
	end,
}

local function wearHat(baby: Part, id: string)
	local hat = WardrobeFx.BuildHat(id)
	if not hat then
		return
	end
	hat:ScaleTo(baby.Size.Y)
	hat:PivotTo(baby.CFrame * CFrame.new(0, baby.Size.Y * 0.47, 0))
	for _, part in hat:GetDescendants() do
		if part:IsA("BasePart") then
			stick(baby, part)
		end
	end
	hat.Parent = baby
end

local function nameTag(baby: Part, text: string)
	local tag = Instance.new("BillboardGui")
	tag.Name = "OutfitName"
	tag.Size = UDim2.fromOffset(140, 28)
	tag.StudsOffset = Vector3.new(0, NAME_TAG_HEIGHT, 0)
	tag.MaxDistance = Config.LeashMaxVisibleStuds
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = tag
	tag.Parent = baby
end

local BabyClothes = {}

BabyClothes.Piece = piece

function BabyClothes.Tint(outfit: BabyDress.Outfit?): Color3?
	local tint = outfit and Dress.Tints[outfit.Tint :: any]
	return if tint then tint.Color else nil
end

function BabyClothes.Wear(baby: Part, outfit: BabyDress.Outfit?)
	if not outfit then
		return
	end
	if typeof(outfit.Hat) == "string" then
		wearHat(baby, outfit.Hat)
	end
	for _, slot in { "Face", "Back" } do
		local builder = BUILDERS[outfit[slot] :: any]
		if builder then
			builder(baby)
		end
	end
	local leash = Dress.LeashColors[outfit.Leash :: any]
	local beam = baby:FindFirstChildOfClass("Beam")
	if leash and beam then
		beam.Color = ColorSequence.new(leash.Color)
	end
	if outfit.Sparkle == false then
		local sparkles = baby:FindFirstChildOfClass("ParticleEmitter")
		if sparkles then
			sparkles:Destroy()
		end
	end
	local first = Config.NamePrefixes[outfit.NamePrefix :: any]
	local second = Config.NameSuffixes[outfit.NameSuffix :: any]
	if first or second then
		nameTag(baby, table.concat({ first or "", second or "" }, " "))
	end
end

return table.freeze(BabyClothes)
