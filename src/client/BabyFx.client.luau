--!strict

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BabyDress = require(ReplicatedStorage.Shared.BabyDress)
local BabySpecies = require(ReplicatedStorage.Shared.BabySpecies)
local Config = require(ReplicatedStorage.Shared.Config)
local BabyLooks = require(script.Parent.BabyLooks)
local BabyClothes = require(script.Parent.BabyClothes)
local LeashPets = require(script.Parent.LeashPets)
local SoundFx = require(script.Parent.SoundFx)

local FACE_INK = Color3.fromRGB(30, 39, 56)
local FACE_SHINE = Color3.new(1, 1, 1)
local FACE_CHEEK = Color3.fromRGB(255, 118, 158)
local FACE_SMILE_PIXELS = 14 -- stroke width on the 800 px wide face canvas
local TAG_TAP_PIXELS = 48 -- a tap this close to a pet on screen shows its name tag
local TAG_SECONDS = 3
local TAGGED_RARITIES = { Legendary = true, Mythic = true }

local visuals: { [Player]: { Part } } = {}
local bodies: { [Player]: BasePart } = {}
type BabyInfo = { Rarity: string, BabyId: string }
local babyRarities: { [Player]: { [string]: BabyInfo } } = {}
local babyOutfits: { [Player]: { [string]: BabyDress.Outfit } } = {}
local dirtyPlayers: { [Player]: boolean } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local plotConnections: { [Instance]: { RBXScriptConnection } } = {}
local blobConnections: { [Instance]: { RBXScriptConnection } } = {}
local plotsDirty = true

local function equippedIds(player: Player): { string }
	local raw = player:GetAttribute("EquippedBabiesJson")
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(decoded) == "table" then decoded else {}
end

local function refreshBabyRarities(player: Player)
	local map: { [string]: BabyInfo } = {}
	local raw = player:GetAttribute("BabiesJson")
	if typeof(raw) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(decoded) == "table" then
			for _, baby in decoded do
				if
					typeof(baby) == "table"
					and typeof(baby.InstanceId) == "string"
					and typeof(baby.Rarity) == "string"
					and typeof(baby.BabyId) == "string"
				then
					map[baby.InstanceId] = { Rarity = baby.Rarity, BabyId = baby.BabyId }
				end
			end
		end
	end
	if next(map) then
		babyRarities[player] = map
	else
		babyRarities[player] = nil
	end
end

local function refreshOutfits(player: Player)
	local raw = player:GetAttribute("BabyOutfitsJson")
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	babyOutfits[player] = if typeof(raw) == "string"
			and ok
			and typeof(decoded) == "table"
		then decoded
		else nil
end

-- A round Frame on the face canvas: centre (x, y) and size (w, h) as fractions of the face.
local function dot(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(w, h)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

-- Built once. The face sits on the baby's front (the way it walks), so it turns with the baby,
-- and everything is sized in fractions of the part, so it grows with the rarity size.
local function addFace(baby: Part)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = baby
	for _, side in { -1, 1 } do
		dot(gui, 0.5 + side * 0.14, 0.4, 0.14, 0.17, FACE_INK)
		dot(gui, 0.5 + side * 0.14 + 0.02, 0.35, 0.05, 0.06, FACE_SHINE)
		local cheek = dot(gui, 0.5 + side * 0.25, 0.6, 0.12, 0.1, FACE_CHEEK)
		cheek.BackgroundTransparency = 0.25
	end
	-- Smile: the lower half of an outlined oval, clipped by a box half its height.
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.fromScale(0.5, 0.56)
	box.Size = UDim2.fromScale(0.18, 0.08)
	box.BackgroundTransparency = 1
	box.ClipsDescendants = true
	box.Parent = gui
	local arc = dot(box, 0.5, 0, 1, 2, FACE_INK)
	arc.BackgroundTransparency = 1
	local line = Instance.new("UIStroke")
	line.Color = FACE_INK
	line.Thickness = FACE_SMILE_PIXELS
	line.Parent = arc
end

local function makeBaby(
	player: Player,
	id: string,
	rarity: string?,
	babyId: string?,
	outfit: BabyDress.Outfit?
): Part
	local baby = Instance.new("Part")
	baby.Name = "BabyHelper"
	baby:SetAttribute("OwnerUserId", player.UserId)
	baby:SetAttribute("BabyInstanceId", id)
	baby:SetAttribute("BabyRarity", rarity or "")
	baby:SetAttribute("BabyId", babyId or "")
	baby.Shape = Enum.PartType.Ball
	baby.Size = Vector3.new(2, 1.7, 2)
	local look = Config.LeashLooks[rarity or ""]
	local species = BabySpecies[babyId or ""]
	baby:SetAttribute("Outfit", BabyDress.Key(outfit))
	baby.Color = BabyClothes.Tint(outfit)
		or if species
			then species.Color
			elseif look then look.LeashColor
			else Color3.fromRGB(196, 169, 255)
	baby.Material = Enum.Material.SmoothPlastic
	if rarity == "Legendary" or rarity == "Mythic" then
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, 0.7, 0)
		a.Parent = baby
		local b = Instance.new("Attachment")
		b.Position = Vector3.new(0, -0.7, 0)
		b.Parent = baby
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Lifetime = 0.4
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 88, 117)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 226, 105)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 181, 255)),
		})
		trail.Parent = baby
	end
	baby.Anchored = true
	baby.CanCollide = false
	baby.CanTouch = false
	baby.CanQuery = false
	baby.CastShadow = false
	addFace(baby)
	LeashPets.dress(baby, rarity, if species then species.Anim else nil)
	BabyLooks.Apply(baby, babyId or "")
	BabyClothes.Wear(baby, outfit)
	baby.Parent = workspace
	return baby
end

local function disconnect(connections: { RBXScriptConnection })
	for _, connection in connections do
		connection:Disconnect()
	end
end

local function invalidatePlots()
	plotsDirty = true
end

local function watchPlot(plot: Instance)
	if plotConnections[plot] then
		return
	end
	plotConnections[plot] = {
		plot.ChildAdded:Connect(invalidatePlots),
		plot.ChildRemoved:Connect(invalidatePlots),
	}
	invalidatePlots()
end

local function refreshBodies()
	local currentBlobs: { [Instance]: boolean } = {}
	local currentBodies: { [Player]: BasePart } = {}
	for plot in plotConnections do
		local blob = plot:FindFirstChild("Blob")
		if not blob then
			continue
		end
		local owner = blob:GetAttribute("OwnerUserId")
		local player = if typeof(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
		-- A blob can replicate before its owner attribute or player.
		if typeof(owner) == "number" and (not player or not playerConnections[player]) then
			continue
		end
		currentBlobs[blob] = true
		if not blobConnections[blob] then
			blobConnections[blob] = {
				blob.ChildAdded:Connect(invalidatePlots),
				blob.ChildRemoved:Connect(invalidatePlots),
				blob:GetAttributeChangedSignal("OwnerUserId"):Connect(invalidatePlots),
			}
		end
		local body = blob:FindFirstChild("Body")
		if player and body and body:IsA("BasePart") then
			currentBodies[player] = body
			if not bodies[player] then
				dirtyPlayers[player] = true
			end
		end
	end
	for blob, connections in blobConnections do
		if not currentBlobs[blob] then
			disconnect(connections)
			blobConnections[blob] = nil
		end
	end
	for player in bodies do
		if not currentBodies[player] then
			dirtyPlayers[player] = true
		end
	end
	bodies = currentBodies
end

local function refreshVisuals(player: Player)
	local ids = if bodies[player] then equippedIds(player) else {}
	local count = math.min(#ids, Config.BabyMaxFollowers)
	local babies = visuals[player] or {}
	while #babies > count do
		local removed = table.remove(babies)
		if removed then
			removed:Destroy()
		end
	end
	if count == 0 then
		visuals[player] = nil
		return
	end

	local rarities = babyRarities[player] or {}
	local outfits = babyOutfits[player] or {}
	for index = 1, count do
		local id = ids[index]
		local info = rarities[id]
		local rarity = if info then info.Rarity else nil
		local baby = babies[index]
		if
			baby
			and baby:GetAttribute("BabyInstanceId") == id
			and baby:GetAttribute("BabyRarity") == (rarity or "")
			and baby:GetAttribute("Outfit") == BabyDress.Key(outfits[id])
		then
			continue
		end
		if baby then
			baby:Destroy()
		end
		babies[index] = makeBaby(player, id, rarity, if info then info.BabyId else nil, outfits[id])
		local body = bodies[player]
		if player == Players.LocalPlayer and body then
			SoundFx.Play("BabyHop", body.Position)
		end
	end
	visuals[player] = babies
end

local function watchPlayer(player: Player)
	local function invalidateEquipment()
		dirtyPlayers[player] = true
	end
	playerConnections[player] = {
		player:GetAttributeChangedSignal("EquippedBabiesJson"):Connect(invalidateEquipment),
		player:GetAttributeChangedSignal("BabiesJson"):Connect(function()
			refreshBabyRarities(player)
			invalidateEquipment()
		end),
		player:GetAttributeChangedSignal("BabyOutfitsJson"):Connect(function()
			refreshOutfits(player)
			invalidateEquipment()
		end),
	}
	refreshBabyRarities(player)
	refreshOutfits(player)
	invalidatePlots()
end

Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(function(player)
	local connections = playerConnections[player]
	if connections then
		disconnect(connections)
		playerConnections[player] = nil
	end
	for blob, watched in blobConnections do
		if blob:GetAttribute("OwnerUserId") == player.UserId then
			disconnect(watched)
			blobConnections[blob] = nil
		end
	end
	bodies[player] = nil
	babyRarities[player] = nil
	babyOutfits[player] = nil
	dirtyPlayers[player] = nil
	refreshVisuals(player)
	LeashPets.forget(player)
end)
for _, player in Players:GetPlayers() do
	watchPlayer(player)
end

CollectionService:GetInstanceAddedSignal("Plot"):Connect(watchPlot)
CollectionService:GetInstanceRemovedSignal("Plot"):Connect(function(plot)
	local connections = plotConnections[plot]
	if connections then
		disconnect(connections)
		plotConnections[plot] = nil
		invalidatePlots()
	end
end)
for _, plot in CollectionService:GetTagged("Plot") do
	watchPlot(plot)
end

RunService.Heartbeat:Connect(function()
	-- Coalesce replication events so a same-frame blob swap keeps its helpers.
	if plotsDirty then
		plotsDirty = false
		refreshBodies()
	end
	for player in dirtyPlayers do
		refreshVisuals(player)
	end
	table.clear(dirtyPlayers)
end)

-- Show-off (#361): tap another player's Legendary or Mythic pet to see its name for a moment.
local function showTag(owner: Player, baby: Part)
	if baby:FindFirstChild("NameTag") then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "NameTag"
	tag.Size = UDim2.fromOffset(180, 44)
	tag.StudsOffset = Vector3.new(0, 3, 0) -- above the outfit name tag
	tag.AlwaysOnTop = true
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.Text = ("%s · %s\n%s's baby"):format(
		tostring(baby:GetAttribute("BabyId")),
		tostring(baby:GetAttribute("BabyRarity")),
		owner.DisplayName
	)
	text.Parent = tag
	tag.Parent = baby
	task.delay(TAG_SECONDS, tag.Destroy, tag)
end

UserInputService.InputBegan:Connect(function(input, processed)
	local camera = workspace.CurrentCamera
	if
		processed
		or not camera
		or (
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		)
	then
		return
	end
	local tap = Vector2.new(input.Position.X, input.Position.Y)
	for owner, babies in visuals do
		if owner == Players.LocalPlayer then
			continue
		end
		for _, baby in babies do
			if TAGGED_RARITIES[baby:GetAttribute("BabyRarity")] then
				local point, onScreen = camera:WorldToViewportPoint(baby.Position)
				if
					onScreen
					and (Vector2.new(point.X, point.Y) - tap).Magnitude <= TAG_TAP_PIXELS
				then
					showTag(owner, baby)
				end
			end
		end
	end
end)

-- Delivery (#361): every pet of the delivering player plays its signature move.
local function watchDeliveries(player: Player)
	player:GetAttributeChangedSignal("LeashDeliveryId"):Connect(function()
		for _, baby in visuals[player] or {} do
			LeashPets.play(baby)
		end
	end)
end
Players.PlayerAdded:Connect(watchDeliveries)
for _, player in Players:GetPlayers() do
	watchDeliveries(player)
end

-- One loop moves every pet: orbit at home, leash-follow when the owner walks away.
RunService.PreRender:Connect(function(dt)
	LeashPets.step(dt, visuals, bodies)
end)
