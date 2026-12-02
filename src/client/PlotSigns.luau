--!strict
-- Plot signs: each plot shows its owner's headshot, name, Pops and blob tier, or "Free plot".
-- Signs are local visuals. They only read the replicated Blob model and player attributes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local PlotSigns = {}

local SIGN_SIZE = Vector3.new(12, 6, 0.4)
local SIGN_OUT = 16 -- studs from the blob anchor toward the plot spawn
local SIGN_SIDE = 20 -- studs to the side, so the sign stays clear of a grown blob
local SIGN_HEIGHT = 8

type Sign = {
	plot: Model,
	part: BasePart,
	headshot: ImageLabel,
	nameLabel: TextLabel,
	popsLabel: TextLabel,
	tierLabel: TextLabel,
	freeLabel: TextLabel,
	ownerId: number?,
	ownerConnections: { RBXScriptConnection },
}

local signs: { [Model]: Sign } = {}

local function findTagged(plot: Model, tag: string): BasePart?
	for _, part in plot:GetDescendants() do
		if part:IsA("BasePart") and CollectionService:HasTag(part, tag) then
			return part
		end
	end
	return nil
end

local function findBlob(plot: Model): (Model?, number?)
	for _, child in plot:GetChildren() do
		local ownerId = child:GetAttribute("OwnerUserId")
		if child:IsA("Model") and child.Name == "Blob" and typeof(ownerId) == "number" then
			return child, ownerId
		end
	end
	return nil, nil
end

-- Returns the local player's blob and plot spawn, once the server has given them a plot.
function PlotSigns.FindOwnPlot(userId: number): (Model?, BasePart?)
	for _, plot in CollectionService:GetTagged("Plot") do
		if plot:IsA("Model") then
			local blob, ownerId = findBlob(plot)
			if blob and ownerId == userId then
				return blob, findTagged(plot, "PlotSpawn")
			end
		end
	end
	return nil, nil
end

local function makeLabel(parent: Instance, name: string, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Font = Enum.Font.FredokaOne
	label.Text = ""
	label.Parent = parent
	return label
end

local function build(plot: Model, anchor: BasePart, spawn: BasePart): Sign
	local offset = spawn.Position - anchor.Position
	local outward = Vector3.new(offset.X, 0, offset.Z).Unit
	local side = outward:Cross(Vector3.yAxis)
	local position = anchor.Position
		+ outward * SIGN_OUT
		+ side * SIGN_SIDE
		+ Vector3.yAxis * SIGN_HEIGHT

	local part = Instance.new("Part")
	part.Name = "PlotSign"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = SIGN_SIZE
	part.Color = Color3.fromRGB(70, 40, 110)
	part.Material = Enum.Material.SmoothPlastic
	-- The front face points along the look vector, toward the plot spawn.
	part.CFrame = CFrame.lookAlong(position, outward)

	local post = Instance.new("Part")
	post.Name = "Post"
	post.Anchored = true
	post.CanCollide = false
	post.CanQuery = false
	post.CanTouch = false
	local postBottom = anchor.Position.Y
	local postTop = position.Y - SIGN_SIZE.Y / 2 + 0.5
	post.Size = Vector3.new(0.6, postTop - postBottom, 0.6)
	post.Color = Color3.fromRGB(110, 75, 50)
	post.Material = Enum.Material.Wood
	post.Position = Vector3.new(position.X, (postTop + postBottom) / 2, position.Z)
	post.Parent = part

	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part

	local headshot = Instance.new("ImageLabel")
	headshot.Name = "Headshot"
	headshot.BackgroundColor3 = Color3.fromRGB(240, 230, 255)
	headshot.Position = UDim2.fromScale(0.04, 0.12)
	headshot.Size = UDim2.fromScale(0.3, 0.76)
	headshot.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = headshot

	local sign: Sign = {
		plot = plot,
		part = part,
		headshot = headshot,
		nameLabel = makeLabel(
			gui,
			"OwnerName",
			UDim2.fromScale(0.38, 0.08),
			UDim2.fromScale(0.58, 0.32)
		),
		popsLabel = makeLabel(
			gui,
			"Pops",
			UDim2.fromScale(0.38, 0.42),
			UDim2.fromScale(0.58, 0.24)
		),
		tierLabel = makeLabel(
			gui,
			"Tier",
			UDim2.fromScale(0.38, 0.68),
			UDim2.fromScale(0.58, 0.24)
		),
		freeLabel = makeLabel(gui, "Free", UDim2.fromScale(0.05, 0.2), UDim2.fromScale(0.9, 0.6)),
		ownerId = nil,
		ownerConnections = {},
	}
	sign.freeLabel.TextXAlignment = Enum.TextXAlignment.Center
	sign.freeLabel.Text = "Free plot"

	part.Parent = workspace
	return sign
end

local function setFree(sign: Sign, free: boolean)
	sign.freeLabel.Visible = free
	sign.headshot.Visible = not free
	sign.nameLabel.Visible = not free
	sign.popsLabel.Visible = not free
	sign.tierLabel.Visible = not free
end

local function updateStats(sign: Sign, owner: Player)
	-- A Wardrobe name (two preset words chosen in M23) replaces the display name on the sign.
	local blobName = owner:GetAttribute("BlobName")
	local named = typeof(blobName) == "string" and blobName ~= ""
	sign.nameLabel.Text = if named then blobName :: string else owner.DisplayName
	local pops = owner:GetAttribute("Pops")
	local tier = owner:GetAttribute("Tier")
	sign.popsLabel.Text = `Pops: {if typeof(pops) == "number" then pops else 0}`
	local tierName = if typeof(tier) == "number" then Config.BlobTiers[tier] else nil
	local tierText = `{tierName or Config.BlobTiers[1]} Blob`
	sign.tierLabel.Text = if named then `{tierText} · {owner.DisplayName}` else tierText
end

local function refresh(sign: Sign)
	local _, ownerId = findBlob(sign.plot)
	local owner = if ownerId then Players:GetPlayerByUserId(ownerId) else nil
	if not owner then
		ownerId = nil
	end
	if ownerId == sign.ownerId then
		return
	end

	for _, connection in sign.ownerConnections do
		connection:Disconnect()
	end
	table.clear(sign.ownerConnections)
	sign.ownerId = ownerId
	sign.headshot.Image = ""

	if not owner or not ownerId then
		setFree(sign, true)
		return
	end

	setFree(sign, false)
	updateStats(sign, owner)
	for _, attribute in { "Pops", "Tier", "BlobName" } do
		table.insert(
			sign.ownerConnections,
			owner:GetAttributeChangedSignal(attribute):Connect(function()
				updateStats(sign, owner)
			end)
		)
	end

	task.spawn(function()
		local ok, image = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			ownerId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
		if ok and sign.ownerId == ownerId then
			sign.headshot.Image = image
		end
	end)
end

local function track(plot: Instance)
	if not plot:IsA("Model") or signs[plot] then
		return
	end
	local anchor = findTagged(plot, "BlobAnchor")
	local spawn = findTagged(plot, "PlotSpawn")
	if not anchor or not spawn then
		-- With streaming, the plot's parts can arrive after the plot itself.
		local waiting: RBXScriptConnection
		waiting = plot.DescendantAdded:Connect(function()
			if findTagged(plot, "BlobAnchor") and findTagged(plot, "PlotSpawn") then
				waiting:Disconnect()
				track(plot)
			end
		end)
		return
	end

	local sign = build(plot, anchor, spawn)
	signs[plot] = sign
	-- Start as a free plot. refresh() returns early when the owner hasn't changed (nil to nil),
	-- so without this a free plot would keep the empty headshot frame from build().
	setFree(sign, true)
	refresh(sign)
	plot.ChildAdded:Connect(function()
		refresh(sign)
	end)
	plot.ChildRemoved:Connect(function()
		refresh(sign)
	end)
	plot.Destroying:Connect(function()
		signs[plot] = nil
		sign.part:Destroy()
	end)
end

function PlotSigns.Init()
	CollectionService:GetInstanceAddedSignal("Plot"):Connect(track)
	for _, plot in CollectionService:GetTagged("Plot") do
		track(plot)
	end
	-- A blob can replicate a moment before its owner's Player object.
	Players.PlayerAdded:Connect(function()
		for _, sign in signs do
			refresh(sign)
		end
	end)
end

return table.freeze(PlotSigns)
