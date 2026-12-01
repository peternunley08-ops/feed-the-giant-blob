--!strict
-- The wish lantern dock (issue #216): a basket of paper lanterns and a small sign at the end
-- of one lake dock. Its prompt opens the color picker; the pick goes to the server, which
-- checks it and tells everyone to float a lantern up (WishLanternFx). Built on each client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlobmasParts = require(script.Parent.BlobmasParts)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WishLanternFx = require(script.Parent.WishLanternFx)
local WishLanternMath = require(ReplicatedStorage.Shared.WishLanternMath)
local WishPicker = require(script.Parent.WishPicker)

local SETTINGS = Config.Season.WishDock
local LAKE = Config.Season.Scenes.Lake
local Ball, Block = BlobmasParts.Ball, BlobmasParts.Block
local WICKER, WOOD = BlobmasParts.GINGER, BlobmasParts.TRUNK
local SHADOW = Color3.fromRGB(28, 42, 82)
local WARM_GLOW = Color3.fromRGB(255, 185, 85)
local BASKET_WIDTH, BASKET_HEIGHT = 2, 1.3
local LANTERN_SIZE = Vector3.new(1.1, 1.5, 1.1)
local LANTERN_RING = 0.5 -- radius of the ring of lanterns in the basket
local SIGN_X = 2 -- the sign stands this far to the side of the basket
local SIGN_POST_HEIGHT = 2.6
local SIGN_SIZE = Vector3.new(2, 0.9, 0.2)

local WishDock = {}

local function buildBasket(folder: Folder, base: CFrame)
	local B = BlobmasParts.makeBuilder(folder)
	B.disc(base, 0, BASKET_HEIGHT, BASKET_WIDTH, WICKER, Enum.Material.Wood)
	local count = #SETTINGS.Colors
	for i, preset in SETTINGS.Colors do
		local a = (i - 1) / count * 2 * math.pi
		local ring =
			Vector3.new(math.cos(a) * LANTERN_RING, BASKET_HEIGHT + 0.5, math.sin(a) * LANTERN_RING)
		B.part(Ball, LANTERN_SIZE, base * CFrame.new(ring), preset.Color, Enum.Material.Neon)
	end
	B.part(
		Ball,
		LANTERN_SIZE,
		base * CFrame.new(0, BASKET_HEIGHT + 1.4, 0),
		WARM_GLOW,
		Enum.Material.Neon
	)

	-- A small wooden sign, written on the side you see walking out from the shore.
	local post = Vector3.new(0.25, SIGN_POST_HEIGHT, 0.25)
	B.part(Block, post, base * CFrame.new(SIGN_X, SIGN_POST_HEIGHT / 2, 0), WOOD)
	local board = B.part(Block, SIGN_SIZE, base * CFrame.new(SIGN_X, SIGN_POST_HEIGHT, 0), WOOD)
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Back
	face.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = "Wish Lanterns"
	label.TextColor3 = WARM_GLOW
	label.TextStrokeColor3 = SHADOW
	label.TextStrokeTransparency = 0.3
	label.TextScaled = true
	label.Parent = face
end

function WishDock.build(decorFolder: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "WishDock"
	folder.Parent = decorFolder

	local base = WishLanternMath.basketCFrame(LAKE.Center, LAKE.Radius, SETTINGS)
	buildBasket(folder, base)

	local anchor =
		BlobmasParts.makeBuilder(folder)
			.part(Block, Vector3.one, base * CFrame.new(0, BASKET_HEIGHT + 1, 0), BlobmasParts.WHITE)
	anchor.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Release a wish lantern"
	prompt.ObjectText = "Wish Lanterns"
	prompt.MaxActivationDistance = SETTINGS.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.WishLantern)
	assert(remote:IsA("RemoteEvent"), "WishLantern must be a RemoteEvent")
	prompt.Triggered:Connect(function()
		WishPicker.open(function(colorIndex: number)
			remote:FireServer(colorIndex)
			-- The server enforces the cooldown; the prompt rests for it so a tap is never wasted.
			prompt.Enabled = false
			task.delay(SETTINGS.CooldownSeconds, function()
				prompt.Enabled = true
			end)
		end)
	end)

	-- Walking out of range closes the picker, so a pick the server would reject can't rest the prompt.
	prompt.PromptHidden:Connect(WishPicker.close)

	WishLanternFx.start(folder)
end

return WishDock
