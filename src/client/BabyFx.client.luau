--!strict

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local visuals: { [Player]: { Part } } = {}
local bodies: { [Player]: BasePart } = {}
local babyRarities: { [Player]: { [string]: string } } = {}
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
	local map: { [string]: string } = {}
	local raw = player:GetAttribute("BabiesJson")
	if typeof(raw) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(decoded) == "table" then
			for _, baby in decoded do
				if
					typeof(baby) == "table"
					and typeof(baby.InstanceId) == "string"
					and typeof(baby.Rarity) == "string"
				then
					map[baby.InstanceId] = baby.Rarity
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

local function makeBaby(player: Player, id: string, rarity: string?): Part
	local baby = Instance.new("Part")
	baby.Name = "BabyHelper"
	baby:SetAttribute("OwnerUserId", player.UserId)
	baby:SetAttribute("BabyInstanceId", id)
	baby:SetAttribute("BabyRarity", rarity or "")
	baby.Shape = Enum.PartType.Ball
	baby.Size = Vector3.new(2, 1.7, 2)
	baby.Color = Color3.fromRGB(196, 169, 255)
	local colors = {
		Common = Color3.fromRGB(220, 202, 250),
		Uncommon = Color3.fromRGB(144, 255, 199),
		Rare = Color3.fromRGB(137, 213, 255),
		Epic = Color3.fromRGB(227, 166, 255),
		Legendary = Color3.fromRGB(255, 219, 120),
	}
	baby.Color = colors[rarity or ""] or baby.Color
	baby.Material = Enum.Material.SmoothPlastic
	if rarity == "Legendary" then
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
	local face = Instance.new("BillboardGui")
	face.Size = UDim2.fromOffset(36, 28)
	face.AlwaysOnTop = false
	face.Adornee = baby
	face.Parent = baby
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(48, 30, 70)
	label.TextStrokeColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ":)"
	label.Parent = face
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
	local count = math.min(#ids, 4)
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
	for index = 1, count do
		local id = ids[index]
		local rarity = rarities[id]
		local baby = babies[index]
		if
			baby
			and baby:GetAttribute("BabyInstanceId") == id
			and baby:GetAttribute("BabyRarity") == (rarity or "")
		then
			continue
		end
		if baby then
			baby:Destroy()
		end
		babies[index] = makeBaby(player, id, rarity)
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
	}
	refreshBabyRarities(player)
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
	dirtyPlayers[player] = nil
	refreshVisuals(player)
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

	local now = os.clock()
	for player, babies in visuals do
		local body = bodies[player]
		local size, position = body.Size, body.Position
		local radius = math.max(size.X, size.Z) / 2 + 2
		for index, baby in babies do
			local angle = now * 0.35 + (index - 1) * math.pi * 2 / #babies
			local hop = math.abs(math.sin(now * 3 + index))
			baby.Position = position
				+ Vector3.new(
					math.cos(angle) * radius,
					-size.Y / 2 + 1 + hop,
					math.sin(angle) * radius
				)
		end
	end
end)
