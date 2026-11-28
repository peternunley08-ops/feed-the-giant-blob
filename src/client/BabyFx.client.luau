--!strict

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local visuals: { [Player]: { Part } } = {}
local equipped: { [Player]: { string } } = {}
local rarities: { [Player]: { [string]: string } } = {}
local function equippedIds(player: Player): { string }
	local raw = player:GetAttribute("EquippedBabiesJson")
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(decoded) == "table" then decoded else {}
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
	label.Text = ":)"
	label.Parent = face
	baby.Parent = workspace
	return baby
end

local function clear(player: Player)
	local babies = visuals[player]
	if babies then
		for _, baby in babies do
			baby:Destroy()
		end
		visuals[player] = nil
	end
	equipped[player] = nil
	rarities[player] = nil
end

local function watch(player: Player)
	local function refresh()
		equipped[player] = equippedIds(player)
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
		rarities[player] = map
	end
	player:GetAttributeChangedSignal("EquippedBabiesJson"):Connect(refresh)
	player:GetAttributeChangedSignal("BabiesJson"):Connect(refresh)
	refresh()
end
Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(clear)
for _, player in Players:GetPlayers() do
	watch(player)
end
RunService.Heartbeat:Connect(function()
	local bodies: { [number]: BasePart } = {}
	for _, plot in CollectionService:GetTagged("Plot") do
		local blob = plot:FindFirstChild("Blob")
		local body = blob and blob:FindFirstChild("Body")
		local owner = blob and blob:GetAttribute("OwnerUserId")
		if body and body:IsA("BasePart") and typeof(owner) == "number" then
			bodies[owner] = body
		end
	end
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local body = bodies[player.UserId]
		local ids = if body then equipped[player] or {} else {}
		local count = math.min(#ids, 4)
		local babies = visuals[player] or {}
		visuals[player] = babies
		while #babies > count do
			local removed = table.remove(babies)
			if removed then
				removed:Destroy()
			end
		end
		for index = 1, count do
			local baby = babies[index]
			if
				baby
				and (
					baby:GetAttribute("BabyInstanceId") ~= ids[index]
					or baby:GetAttribute("BabyRarity")
						~= ((rarities[player] or {})[ids[index]] or "")
				)
			then
				baby:Destroy()
				babies[index] = makeBaby(player, ids[index], (rarities[player] or {})[ids[index]])
			elseif not baby then
				babies[index] = makeBaby(player, ids[index], (rarities[player] or {})[ids[index]])
			end
		end
		if body then
			local radius = math.max(body.Size.X, body.Size.Z) / 2 + 2
			for index, baby in babies do
				local angle = now * 0.35 + (index - 1) * math.pi * 2 / count
				local hop = math.abs(math.sin(now * 3 + index))
				baby.Position = body.Position
					+ Vector3.new(
						math.cos(angle) * radius,
						-body.Size.Y / 2 + 1 + hop,
						math.sin(angle) * radius
					)
			end
		end
	end
end)
