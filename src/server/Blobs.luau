--!strict

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local DropMath = require(ReplicatedStorage.Shared.DropMath)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local MutationMath = require(ReplicatedStorage.Shared.MutationMath)
local PopReachMath = require(ReplicatedStorage.Shared.PopReachMath)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local Friends = require(script.Parent.Friends)
local Babies = require(script.Parent.Babies)
local Badges = require(script.Parent.Badges)
local BonusSources = require(script.Parent.BonusSources)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local SnackStand = require(script.Parent.SnackStand)
local Referrals = require(script.Parent.Referrals)
local Wardrobe = require(script.Parent.Wardrobe)
local WeeklyLimited = require(script.Parent.WeeklyLimited)
local BlobPass = require(script.Parent.BlobPass)
local RemoteGuard = require(script.Parent.RemoteGuard)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)

type Plot = {
	model: Model,
	anchor: BasePart,
	button: BasePart,
	spawn: BasePart,
}
-- One blob part at scale 1, placed from the blob's pivot.
type Piece = { part: BasePart, size: Vector3, offset: Vector3, rotation: CFrame }
type Blob = {
	plot: Plot,
	model: Model,
	body: BasePart,
	mouth: BasePart,
	tierHighlight: Highlight?,
	prompt: ProximityPrompt,
	pivot: CFrame,
	pieces: { Piece },
	scale: number,
	faceScale: number, -- the scale every other part was last given
	baseColor: Color3,
	characterAdded: RBXScriptConnection?,
	rebirthing: boolean?,
}

local tierColors = {
	Blue = Color3.fromRGB(80, 159, 255),
	Pink = Color3.fromRGB(255, 120, 193),
	Gold = Color3.fromRGB(255, 204, 62),
	Galaxy = Color3.fromRGB(113, 70, 203),
	Rainbow = Color3.fromRGB(124, 236, 230),
}

local starterColors: { [string]: Color3 } = {}
for _, look in Config.StarterBlobs.Looks do
	starterColors[look.Id] = look.Color
end

local Blobs = {}

-- Pivots a character so its feet rest on `ground`, facing `look` (flat). Returns the CFrame used.
function Blobs.StandAt(character: Model, ground: Vector3, look: Vector3): CFrame
	local bounds, size = character:GetBoundingBox()
	local pivotHeight = character:GetPivot().Position.Y - (bounds.Position.Y - size.Y / 2)
	local destination = CFrame.lookAlong(ground + Vector3.yAxis * pivotHeight, look)
	character:PivotTo(destination)
	return destination
end

local rng = Random.new()
local starryAnnouncementId = 0
local plots: { [number]: Plot } = {}
local claimed: { [Plot]: boolean } = {}
local blobs: { [Player]: Blob } = {}

local function sanitizeMutation(mutation: any): string
	if typeof(mutation) == "string" and MutationMath.IsValid(mutation) then
		return mutation
	end
	return "None"
end

local function sanitizeLuckyMeter(value: any): number
	if typeof(value) == "number" and value == value and value >= 0 and value < math.huge then
		return math.floor(value)
	end
	return 0
end

local function recordDexDiscovery(
	owner: Player,
	data: PlayerData.Data,
	tier: number,
	mutationId: string,
	completedTierPayout: number?
)
	if typeof(data.DexCells) ~= "table" then
		data.DexCells = {}
	end
	if typeof(data.DexClaimedRows) ~= "table" then
		data.DexClaimedRows = {}
	end
	if typeof(data.DexClaimedCols) ~= "table" then
		data.DexClaimedCols = {}
	end
	if typeof(data.Cosmetics) ~= "table" then
		data.Cosmetics = {}
	end

	local key = MutationMath.DexKey(tier, mutationId)
	local isNew = data.DexCells[key] ~= true
	data.DexCells[key] = true
	local total, row, column = 0, 0, 0
	for tierIndex in Config.BlobTiers do
		for _, mutation in Config.Mutations do
			if data.DexCells[MutationMath.DexKey(tierIndex, mutation.Id)] == true then
				total += 1
				if mutation.Id == mutationId then
					row += 1
				end
				if tierIndex == tier then
					column += 1
				end
			end
		end
	end

	local rewards = {}
	local coins = 0
	if isNew and completedTierPayout then
		-- Match CoinPileAmount's per-throw rounding before applying the reward duration.
		local food = Config.Foods[math.clamp(math.floor(data.FoodLevel), 1, #Config.Foods)]
		local cooldown =
			Config.ArmCooldowns[math.clamp(math.floor(data.ArmLevel), 1, #Config.ArmCooldowns)]
		local incomePerSec = math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier)) / cooldown
		local estimated = math.floor(incomePerSec * Config.DexCellRewardSeconds)
		local cap = math.floor(completedTierPayout * Config.DexCellRewardPopShare)
		local reward = math.max(1, math.min(estimated, cap))
		if PlayerData.AddCash(owner, reward) then
			coins = reward
		end
		local tierName = Config.BlobTiers[tier]
		local hat = Config.DexRowRewards[mutationId]
		if hat and row == #Config.BlobTiers and not data.DexClaimedRows[mutationId] then
			data.DexClaimedRows[mutationId] = true
			-- Grant saves to Cosmetics and refreshes the Wardrobe at once.
			Wardrobe.Grant(owner, hat)
			table.insert(rewards, hat)
		end
		local decoration = Config.DexColRewards[tierName]
		if decoration and column == #Config.Mutations and not data.DexClaimedCols[tierName] then
			data.DexClaimedCols[tierName] = true
			Wardrobe.Grant(owner, decoration)
			table.insert(rewards, decoration)
		end
	end

	local function encodeJson(value: any): string
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, value)
		return if ok and typeof(encoded) == "string" then encoded else "{}"
	end

	owner:SetAttribute("DexCellsJson", encodeJson(data.DexCells))
	owner:SetAttribute("DexRowsJson", encodeJson(data.DexClaimedRows))
	owner:SetAttribute("DexColsJson", encodeJson(data.DexClaimedCols))
	owner:SetAttribute("DexUnlockedCount", total)
	if isNew and completedTierPayout then
		owner:SetAttribute("DexNewCellKey", key)
		owner:SetAttribute("DexNewCellCoins", coins)
		owner:SetAttribute("DexNewCellReward", table.concat(rewards, " + "))
		owner:SetAttribute("DexNewCellId", (owner:GetAttribute("DexNewCellId") :: number? or 0) + 1)
	end
end

local function applyTierAppearance(blob: Blob, tierName: string)
	local color = tierColors[tierName] or blob.baseColor
	blob.body.Color = color

	local highlight = blob.tierHighlight
	if tierName == "Gold" or tierName == "Galaxy" or tierName == "Rainbow" then
		if not highlight then
			highlight = Instance.new("Highlight")
			highlight.Name = "TierHighlight"
			highlight.Adornee = blob.body
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Parent = blob.model
			blob.tierHighlight = highlight
		end
		highlight.FillColor = color
		highlight.OutlineColor = color
		highlight.FillTransparency = 1
		highlight.OutlineTransparency = 0
	elseif highlight then
		highlight:Destroy()
		blob.tierHighlight = nil
	end
end

local function syncDex(owner: Player, data: PlayerData.Data)
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data.TiersUnlocked)
	if ok then
		owner:SetAttribute("TiersUnlocked", encoded)
	end
end

-- Each part resized here is sent to every player. Nearby, clients hide these parts and draw
-- their own copy from Body's size (BlobLife), so a bite resizes only Body and Mouth, which
-- gameplay reads. The rest is seen from far away and follows once it is this far behind.
local FACE_LAG = 0.03

local function resize(blob: Blob, scale: number)
	local everyPart = math.abs(scale / blob.faceScale - 1) > FACE_LAG
	blob.scale = scale
	if everyPart then
		blob.faceScale = scale
	end
	for _, piece in blob.pieces do
		local part = piece.part
		if everyPart or part == blob.body or part == blob.mouth then
			part.Size = piece.size * scale
			part.CFrame = blob.pivot * CFrame.new(piece.offset * scale) * piece.rotation
		end
	end
end

local function render(owner: Player, blob: Blob, data: PlayerData.Data)
	local popMass = BlobMath.PopMass(data.Tier, data.BigBangs)
	local scale = BlobMath.Scale(data.Mass, data.Tier, data.BigBangs)
	local ready = data.Mass >= popMass

	data.BestBlobSize = math.max(data.BestBlobSize, math.round(Config.BlobBaseSize * scale * 100))
	resize(blob, scale)
	blob.model:SetAttribute("Scale", scale)
	blob.model:SetAttribute("ReadyToPop", ready)
	blob.model:SetAttribute("Mutation", data.Mutation)
	blob.prompt.Enabled = ready
	owner:SetAttribute("Mass", data.Mass)
	owner:SetAttribute("PopMass", popMass)
	owner:SetAttribute("Tier", data.Tier)
	owner:SetAttribute("Mutation", data.Mutation)
	owner:SetAttribute("LuckyMeter", data.LuckyMeter)
	owner:SetAttribute("Pops", data.Pops)
	owner:SetAttribute("RainbowPops", data.RainbowPops)
end

function Blobs.AddMass(owner: Player, mass: number)
	local blob = blobs[owner]
	local data = PlayerData.Get(owner)
	if not blob or blob.rebirthing or not data or not (mass > 0 and mass < math.huge) then
		return
	end

	local cappedMass = math.min(data.Mass + mass, BlobMath.PopMass(data.Tier, data.BigBangs))
	if cappedMass ~= data.Mass then
		data.Mass = cappedMass
		render(owner, blob, data)
	end
end

local function characterRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then root else nil
end

-- twinBonus: the coins this POP adds to a Twin POP (Bonuses.TwinPop).
type PopRecord = { at: number, twinBonus: number, twinClaimed: boolean }
local recentPops: { [Player]: PopRecord } = {}
local twinPopId = 0

local function awardTwinPop(owner: Player, twinBonus: number)
	local now = os.clock()
	local current = { at = now, twinBonus = twinBonus, twinClaimed = false }
	recentPops[owner] = current
	local partner: Player? = nil
	local match: PopRecord? = nil
	for friend, record in recentPops do
		if
			not record.twinClaimed
			and now - record.at <= Config.TwinPopWindowSeconds
			and (not match or record.at > match.at)
			and Friends.AreFriends(owner, friend)
			and PlayerData.Get(friend)
		then
			partner, match = friend, record
		end
	end
	if partner and match then
		current.twinClaimed = true
		match.twinClaimed = true
		PlayerData.AddCash(owner, twinBonus)
		PlayerData.AddCash(partner, match.twinBonus)
		twinPopId += 1
		local partnerName = if partner.DisplayName == "" then partner.Name else partner.DisplayName
		local ownerName = if owner.DisplayName == "" then owner.Name else owner.DisplayName
		ReplicatedStorage:SetAttribute("TwinPopNames", partnerName .. " & " .. ownerName)
		ReplicatedStorage:SetAttribute(
			"TwinPopUserIds",
			string.format("%d,%d", partner.UserId, owner.UserId)
		)
		ReplicatedStorage:SetAttribute("TwinPopId", twinPopId)
	end
end

local function pop(owner: Player, blob: Blob, player: Player)
	if player ~= owner or blobs[owner] ~= blob or not blob.prompt.Enabled then
		return
	end

	local data = PlayerData.Get(owner)
	local root = characterRoot(owner)
	if not data or not root or data.Mass < BlobMath.PopMass(data.Tier, data.BigBangs) then
		return
	end
	if
		not PopReachMath.canPop(
			root.Position,
			root.CFrame.LookVector,
			blob.plot.anchor.Position,
			blob.plot.button.Position
		)
	then
		return
	end

	blob.prompt.Enabled = false
	local currentMutation = sanitizeMutation(data.Mutation)
	local basePayout = BlobMath.PopPayout(data.Tier, currentMutation)
	-- Pass id 0 returns immediately. A real id can yield, so the prompt is already off.
	local doubleCoins = Purchases.OwnsPass(owner, PurchaseConfig.Passes.DoubleCoins)
	if blobs[owner] ~= blob or blob.rebirthing or PlayerData.Get(owner) ~= data then
		return
	end
	-- Mutation, Big Bang, baby helpers, Double Coins and Star Sprinkles are combined and
	-- capped in Bonuses. Read the Sprinkles after the yielding pass lookup and use them
	-- only after payment.
	local tierPayout = BlobMath.PopPayout(data.Tier, nil)
	local bonuses = BonusSources.Pop(
		owner,
		data,
		currentMutation,
		doubleCoins,
		SnackStand.PeekPopMultiplier(owner)
	)
	local payout = Bonuses.ApplyPop(tierPayout, bonuses)
	if not PlayerData.AddCash(owner, payout) then
		blob.prompt.Enabled = true
		return
	end

	SnackStand.ConsumePopMultiplier(owner)
	awardTwinPop(owner, Bonuses.TwinPop(tierPayout, bonuses))
	-- Capture the full body before render resets its scale for the next tier.
	owner:SetAttribute("LastPopCenter", blob.body.Position)
	owner:SetAttribute("LastPopSize", blob.body.Size)
	data.Mass = 0
	local popsBefore = data.Pops
	data.Pops += 1
	data.TutorialDone = true
	owner:SetAttribute("TutorialDone", true)
	task.spawn(Referrals.OnJoinerFirstPop, owner, popsBefore)
	WeeklyLimited.OnPop(owner)
	BlobPass.OnPop(owner)
	-- The Mega POP text shows this exact payout. One attribute carries "pops:payout" in a
	-- single write, so the client can never pair an amount with a different POP.
	owner:SetAttribute("PopPayout", MegaPopMath.EncodePayout(data.Pops, payout))
	if data.Tier >= #Config.BlobTiers then
		data.RainbowPops += 1
	end
	if data.Pops > 0 and data.Pops % Config.EggEveryPops == 0 then
		Babies.OnPop(owner, data.Pops)
	end
	data.Tier = math.min(data.Tier + 1, #Config.BlobTiers)
	local tierName = Config.BlobTiers[data.Tier]
	data.TiersUnlocked[tierName] = true
	local luckyMeter = sanitizeLuckyMeter(data.LuckyMeter)
	local forcedMutation = data.GuaranteedMutation == true
	local nextMutation = MutationMath.Roll(rng, luckyMeter, forcedMutation)
	data.Mutation = nextMutation
	data.LuckyMeter = if nextMutation == "None" then luckyMeter + 1 else 0
	if forcedMutation and nextMutation ~= "None" then
		data.GuaranteedMutation = false
		owner:SetAttribute("GuaranteedMutation", false)
	end
	recordDexDiscovery(owner, data, data.Tier, nextMutation, tierPayout)
	Badges.CheckMilestones(owner, data)
	if nextMutation == "Starry" then
		local displayName = if owner.DisplayName == "" then owner.Name else owner.DisplayName
		starryAnnouncementId += 1
		ReplicatedStorage:SetAttribute("StarryAnnouncementPlayer", displayName)
		ReplicatedStorage:SetAttribute("StarryAnnouncementId", starryAnnouncementId)
	end
	applyTierAppearance(blob, tierName)
	syncDex(owner, data)
	render(owner, blob, data)

	local splash = math.floor(basePayout * Config.PopSplashShare)
	for _, nearby in Players:GetPlayers() do
		if nearby ~= owner then
			local nearbyRoot = characterRoot(nearby)
			if
				nearbyRoot
				and (nearbyRoot.Position - blob.plot.anchor.Position).Magnitude
					<= Config.PopSplashRadius
			then
				PlayerData.AddCash(nearby, splash)
			end
		end
	end
end

local function claimPlot(): Plot?
	for index = 1, Config.PlotsPerServer do
		local plot = plots[index]
		if plot and not claimed[plot] then
			claimed[plot] = true
			return plot
		end
	end
	return nil
end

local blobTemplate: Model? = nil

local function spawnBlob(player: Player, template: Model, previousPlot: Plot?)
	local data = PlayerData.Get(player)
	if not data or blobs[player] or player.Parent ~= Players then
		return
	end
	local plot = previousPlot or claimPlot()
	if not plot then
		return
	end

	local model = template:Clone()
	local body, mouth = model:FindFirstChild("Body"), model:FindFirstChild("Mouth")
	assert(body and body:IsA("BasePart"), "BlobTemplate needs a Body part")
	assert(mouth and mouth:IsA("BasePart"), "BlobTemplate needs a Mouth part")
	model.Name = "Blob"
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("FrenzyFeeders", 0)
	model:SetAttribute("FrenzyMultiplier", 1)
	model:SetAttribute("BuddyBonusPercent", 0)
	model:SetAttribute("Shape", data.Shape)
	local direction = plot.spawn.Position - plot.anchor.Position
	local facing = Vector3.new(direction.X, 0, direction.Z).Unit
	-- The template's face points along its local positive Z axis.
	model:PivotTo(CFrame.lookAlong(plot.anchor.Position, -facing))
	local pivot, unit = model:GetPivot(), Config.BlobBaseSize / body.Size.Y
	local pieces: { Piece } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- The full-size blob overlaps the pop button.
			part.CanCollide = false
			local offset = pivot:ToObjectSpace(part.CFrame)
			table.insert(pieces, {
				part = part,
				size = part.Size * unit,
				offset = offset.Position * unit,
				rotation = offset.Rotation,
			})
		end
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BlobPopPrompt"
	prompt.ActionText = "POP!"
	prompt.HoldDuration = Config.PopPromptHoldSeconds
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.MaxActivationDistance = Config.PopReach.PromptRange
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = plot.button

	local blob: Blob = {
		plot = plot,
		model = model,
		body = body,
		mouth = mouth,
		prompt = prompt,
		pivot = pivot,
		pieces = pieces,
		scale = 1,
		faceScale = 0, -- so the first render sizes every part
		baseColor = starterColors[data.StarterBlob] or body.Color,
	}
	blobs[player] = blob
	prompt.Triggered:Connect(function(triggeringPlayer)
		pop(player, blob, triggeringPlayer)
	end)

	data.Tier = BlobMath.LadderTier(data.Tier)
	data.Mass = math.clamp(data.Mass, 0, BlobMath.PopMass(data.Tier, data.BigBangs))
	data.Mutation = sanitizeMutation(data.Mutation)
	data.LuckyMeter = sanitizeLuckyMeter(data.LuckyMeter)
	local tierName = Config.BlobTiers[data.Tier]
	data.TiersUnlocked[tierName] = true
	recordDexDiscovery(player, data, data.Tier, data.Mutation, nil)
	applyTierAppearance(blob, tierName)
	syncDex(player, data)
	render(player, blob, data)
	model.Parent = plot.model

	local function moveToPlot(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 15)
		if
			not root
			or not root:IsA("BasePart")
			or blobs[player] ~= blob
			or player.Character ~= character
		then
			return
		end
		local ground = plot.spawn.Position + Vector3.yAxis * (plot.spawn.Size.Y / 2)
		local destination = Blobs.StandAt(character, ground, -facing)
		task.defer(function()
			if player.Character == character and blobs[player] == blob then
				character:PivotTo(destination)
			end
		end)
	end

	blob.characterAdded = player.CharacterAdded:Connect(moveToPlot)
	if player.Character then
		task.spawn(moveToPlot, player.Character)
	end
end

export type PlotInfo = {
	model: Model,
	anchor: BasePart,
	button: BasePart,
	spawn: BasePart,
	-- The blob's current footprint: its center and its X/Z radius in studs (half the size
	-- for the Ball body, the half-diagonal for any other shape). It grows as the blob
	-- fills; Drops re-checks it every poll.
	blobCenter: Vector3,
	blobRadius: number,
}

-- The mouth of the owner's blob and the plot it stands on, or nil while they have no blob.
function Blobs.MouthOf(owner: Player): (BasePart?, Model?)
	local blob = blobs[owner]
	if not blob or not blob.model.Parent then
		return nil, nil
	end
	return blob.mouth, blob.plot.model
end

-- The owner's plot parts and blob size, or nil while they have no blob (or are rebirthing).
function Blobs.PlotOf(owner: Player): PlotInfo?
	local blob = blobs[owner]
	if not blob or blob.rebirthing or not blob.model.Parent then
		return nil
	end
	local plot = blob.plot
	return {
		model = plot.model,
		anchor = plot.anchor,
		button = plot.button,
		spawn = plot.spawn,
		blobCenter = blob.body.Position,
		blobRadius = DropMath.BlobRadius(
			blob.body.Size.X,
			blob.body.Size.Z,
			blob.body:IsA("Part") and blob.body.Shape == Enum.PartType.Ball
		),
	}
end

function Blobs.SetShape(player: Player, shape: string)
	local blob = blobs[player]
	if blob then
		blob.model:SetAttribute("Shape", shape)
	end
end

function Blobs.SetStarterLook(player: Player, color: Color3)
	local blob = blobs[player]
	local data = PlayerData.Get(player)
	if not blob or not data then
		return
	end
	blob.baseColor = color
	applyTierAppearance(blob, Config.BlobTiers[data.Tier])
end

local function removeBlob(player: Player, blob: Blob)
	blobs[player] = nil
	if blob.characterAdded then
		blob.characterAdded:Disconnect()
	end
	blob.prompt:Destroy()
	blob.model:Destroy()
end

function Blobs.IsRebirthing(player: Player): boolean
	local blob = blobs[player]
	return blob ~= nil and blob.rebirthing == true
end

function Blobs.BeginBigBang(player: Player): boolean
	local blob = blobs[player]
	if not blob or not blobTemplate or blob.rebirthing or player.Parent ~= Players then
		return false
	end
	blob.rebirthing = true
	blob.prompt.Enabled = false
	blob.model:SetAttribute("ReadyToPop", false)
	return true
end

function Blobs.RespawnAfterBigBang(player: Player)
	local blob, template = blobs[player], blobTemplate
	if not blob or not blob.rebirthing or not template then
		return
	end

	local initialScale = blob.scale
	local dotScale = math.min(initialScale, Config.BigBangDotScale)
	local elapsed = 0
	while elapsed < Config.BigBangShrinkSeconds do
		elapsed += RunService.Heartbeat:Wait()
		if blobs[player] ~= blob then
			return
		end
		local progress = math.min(elapsed / Config.BigBangShrinkSeconds, 1)
		resize(blob, initialScale + (dotScale - initialScale) * progress)
	end

	player:SetAttribute("LastBigBangShape", player:GetAttribute("Shape"))
	player:SetAttribute(
		"BigBangEventId",
		(player:GetAttribute("BigBangEventId") :: number? or 0) + 1
	)
	task.wait(Config.BigBangFlashLeadSeconds)
	if blobs[player] ~= blob or player.Parent ~= Players then
		return
	end

	removeBlob(player, blob)
	spawnBlob(player, template, blob.plot)
	local newborn = blobs[player]
	if not newborn then
		claimed[blob.plot] = nil
		return
	end

	task.wait(Config.BigBangBlinkDelaySeconds)
	if blobs[player] ~= newborn then
		return
	end
	local eyes: { [BasePart]: number } = {}
	for _, name in { "EyeLeft", "EyeRight", "PupilLeft", "PupilRight", "ShineLeft", "ShineRight" } do
		local eye = newborn.model:FindFirstChild(name)
		if eye and eye:IsA("BasePart") then
			eyes[eye] = eye.Transparency
			eye.Transparency = 1
		end
	end
	task.wait(Config.BigBangBlinkSeconds)
	if blobs[player] == newborn then
		for eye, transparency in eyes do
			eye.Transparency = transparency
		end
	end
end

local function findTaggedPart(plot: Model, tag: string): BasePart?
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and part:IsDescendantOf(plot) then
			return part
		end
	end
	return nil
end

function Blobs.StudioSetMutation(player: Player, mutationId: string, luckyMeter: number?)
	if not RunService:IsStudio() then
		return
	end
	if not MutationMath.IsValid(mutationId) then
		warn("Blobs.StudioSetMutation: unknown mutation " .. tostring(mutationId))
		return
	end
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.Mutation = mutationId
	if luckyMeter ~= nil then
		data.LuckyMeter = sanitizeLuckyMeter(luckyMeter)
	end
	recordDexDiscovery(player, data, data.Tier, data.Mutation, nil)
	local blob = blobs[player]
	if blob then
		render(player, blob, data)
	else
		player:SetAttribute("Mutation", data.Mutation)
		player:SetAttribute("LuckyMeter", data.LuckyMeter)
	end
end

function Blobs.Init()
	local map = workspace:FindFirstChild("Map")
	local templates = map and map:FindFirstChild("Templates")
	local template = templates and templates:FindFirstChild("BlobTemplate")
	if not map or not template or not template:IsA("Model") then
		warn(
			"Feed the Giant Blob: Workspace.Map.Templates.BlobTemplate is missing. Connect Rojo to localhost:34874 and sync."
		)
		return
	end

	blobTemplate = template
	for _, model in CollectionService:GetTagged("Plot") do
		if model:IsA("Model") and model:IsDescendantOf(map) then
			local index = model:GetAttribute("Index")
			local anchor = findTaggedPart(model, "BlobAnchor")
			local button = findTaggedPart(model, "PopButton")
			local spawn = findTaggedPart(model, "PlotSpawn")
			if typeof(index) == "number" and anchor and button and spawn then
				plots[index] = { model = model, anchor = anchor, button = button, spawn = spawn }
			end
		end
	end

	-- The HUD and prompt share ownership, readiness, reach and facing checks.
	RemoteGuard.On(RemoteNames.PopNow, 2, function(...: any): boolean
		return select("#", ...) == 0
	end, function(player: Player)
		local blob = blobs[player]
		if blob then
			pop(player, blob, player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		recentPops[player] = nil
		local blob = blobs[player]
		if blob then
			removeBlob(player, blob)
			claimed[blob.plot] = nil
		end
	end)

	-- PlayerData fires CashChanged once the profile is ready, including on join.
	PlayerData.CashChanged:Connect(function(player)
		spawnBlob(player, template)
	end)
	for _, player in Players:GetPlayers() do
		spawnBlob(player, template)
	end
end

return table.freeze(Blobs)
