--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local TwinPopMath = require(ReplicatedStorage.Shared.TwinPopMath)
local PopupQueue = require(script.Parent.PopupQueue)
local player = Players.LocalPlayer
local FrenzyFx = {}
local gold = Color3.fromRGB(255, 214, 90)
local segmentCount = 24

local function effectPart(): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = gold
	return part
end

local function style(label: TextLabel)
	label.BackgroundColor3 = Color3.fromRGB(53, 28, 85)
	label.BackgroundTransparency = 0.12
	label.TextColor3 = Color3.fromRGB(255, 243, 198)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Active = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = label
end

local function watch(blob: Model, body: BasePart): () -> ()
	local folder = Instance.new("Folder")
	folder.Name = "FrenzyRing"
	local segments: { Part } = {}
	for index = 1, segmentCount do
		local part = effectPart()
		part.Parent = folder
		segments[index] = part
	end

	local sparks = Instance.new("Sparkles")
	sparks.SparkleColor = gold
	sparks.Parent = segments[1]

	local tag = Instance.new("BillboardGui")
	tag.Adornee = body
	tag.Size = UDim2.fromOffset(156, 46)
	tag.MaxDistance = 100
	tag.Parent = folder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 24)
	style(label)
	label.Parent = tag

	local portraits = Instance.new("Frame")
	portraits.BackgroundTransparency = 1
	portraits.Position = UDim2.fromOffset(0, 25)
	portraits.Size = UDim2.new(1, 0, 0, 20)
	portraits.Parent = tag
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 2)
	layout.Parent = portraits

	local shownIds: string? = nil
	local function refreshPortraits()
		local ids = blob:GetAttribute("FrenzyFeederIds")
		if typeof(ids) ~= "string" or ids == shownIds then
			return
		end
		shownIds = ids
		for _, child in portraits:GetChildren() do
			if child:IsA("ImageLabel") then
				child:Destroy()
			end
		end
		for _, id in string.split(ids, ",") do
			local userId = tonumber(id)
			if userId and userId > 0 then
				local portrait = Instance.new("ImageLabel")
				portrait.BackgroundTransparency = 1
				portrait.Size = UDim2.fromOffset(20, 20)
				portrait.Parent = portraits
				task.spawn(function()
					local ok, url = pcall(function()
						return Players:GetUserThumbnailAsync(
							userId,
							Enum.ThumbnailType.HeadShot,
							Enum.ThumbnailSize.Size48x48
						)
					end)
					if ok and portrait.Parent then
						portrait.Image = url
					end
				end)
			end
		end
	end

	local function refresh()
		local feeders = blob:GetAttribute("FrenzyFeeders")
		if typeof(feeders) ~= "number" or feeders < 2 then
			folder.Parent = nil
			return
		end

		local radius = math.max(body.Size.X, body.Size.Z) * 0.57
		local center = blob:GetPivot().Position + Vector3.yAxis * 0.2
		local step = 2 * math.pi / segmentCount
		for index, part in segments do
			local angle = step * index
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			part.CFrame = CFrame.lookAt(center + offset, center)
			part.Size = Vector3.new(2 * radius * math.tan(step / 2), 0.15, 0.22)
		end
		tag.StudsOffsetWorldSpace = Vector3.yAxis * (body.Size.Y / 2 + 4.8)
		label.Text =
			string.format("FRENZY x%g!", tonumber(blob:GetAttribute("FrenzyMultiplier")) or 1)
		refreshPortraits()
		folder.Parent = workspace
	end

	local connections = {
		blob:GetAttributeChangedSignal("FrenzyFeeders"):Connect(refresh),
		blob:GetAttributeChangedSignal("FrenzyFeederIds"):Connect(refresh),
		blob:GetAttributeChangedSignal("FrenzyMultiplier"):Connect(refresh),
		blob:GetAttributeChangedSignal("Scale"):Connect(refresh),
	}
	refresh()
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		folder:Destroy()
	end
end

local function confetti(center: Vector3)
	for index = 1, 20 do
		local piece = effectPart()
		piece.Size = Vector3.new(0.35, 0.15, 0.6)
		piece.Color = Color3.fromHSV(index / 20, 0.72, 1)
		piece.Position = center
		piece.Parent = workspace
		local angle = index * 2.4
		local destination = center
			+ Vector3.new(math.cos(angle) * 8, 3 + index % 7, math.sin(angle) * 8)
		local tween = TweenService:Create(piece, TweenInfo.new(0.85), {
			Position = destination,
			Orientation = Vector3.new(index * 29, index * 13, index * 21),
			Transparency = 1,
		})
		tween.Completed:Once(function()
			piece:Destroy()
		end)
		tween:Play()
	end
end

function FrenzyFx.Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FrenzyHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local chip = Instance.new("TextLabel")
	-- At 360 px this sits between the left HUD column and the Babies button.
	chip.Position = UDim2.new(1, -98, 0, 124)
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Size = UDim2.fromOffset(100, 38)
	style(chip)
	chip.Parent = gui

	local function refreshChip()
		local count = tonumber(player:GetAttribute("FriendsInServer")) or 0
		local bonus = math.min(count * Config.BuddyCoinBonus, Config.BuddyCoinBonusMax)
		chip.Visible = count > 0
		chip.Text = string.format(
			"%d %s here\nFeed together\nfor +%d%% coins",
			count,
			if count == 1 then "friend" else "friends",
			math.round(bonus * 100)
		)
	end
	player:GetAttributeChangedSignal("FriendsInServer"):Connect(refreshChip)
	refreshChip()

	local plots: { [Instance]: () -> () } = {}
	local function removePlot(plot: Instance)
		local cleanup = plots[plot]
		if cleanup then
			plots[plot] = nil
			cleanup()
		end
	end

	local function addPlot(plot: Instance)
		if plots[plot] then
			return
		end
		local stopWatching: (() -> ())? = nil
		local watchedBlob: Model? = nil
		local bodyDestroying: RBXScriptConnection? = nil
		local function clearBlob()
			if stopWatching then
				stopWatching()
				stopWatching = nil
			end
			if bodyDestroying then
				bodyDestroying:Disconnect()
				bodyDestroying = nil
			end
			watchedBlob = nil
		end
		local function attach()
			local blob = plot:FindFirstChild("Blob")
			local body = blob and blob:FindFirstChild("Body")
			if
				blob
				and blob:IsA("Model")
				and body
				and body:IsA("BasePart")
				and blob ~= watchedBlob
			then
				clearBlob()
				watchedBlob = blob
				stopWatching = watch(blob, body)
				bodyDestroying = blob.Destroying:Connect(clearBlob)
			end
		end
		local added = plot.DescendantAdded:Connect(attach)
		local removing = plot.ChildRemoved:Connect(function(child)
			if child == watchedBlob then
				clearBlob()
			end
		end)
		local destroying = plot.Destroying:Connect(function()
			removePlot(plot)
		end)
		plots[plot] = function()
			added:Disconnect()
			removing:Disconnect()
			destroying:Disconnect()
			clearBlob()
		end
		attach()
	end
	CollectionService:GetInstanceAddedSignal("Plot"):Connect(addPlot)
	CollectionService:GetInstanceRemovedSignal("Plot"):Connect(removePlot)
	for _, plot in CollectionService:GetTagged("Plot") do
		addPlot(plot)
	end

	local function lastSpotlightId(): number?
		local initial =
			TwinPopMath.DecodeSpotlight(ReplicatedStorage:GetAttribute("TwinPopSpotlight"))
		return if initial then initial.id else nil
	end
	local lastId = lastSpotlightId()
	local banner: TextLabel? = nil
	ReplicatedStorage:GetAttributeChangedSignal("TwinPopSpotlight"):Connect(function()
		task.defer(function()
			local spotlight =
				TwinPopMath.DecodeSpotlight(ReplicatedStorage:GetAttribute("TwinPopSpotlight"))
			if not spotlight or spotlight.id == lastId then
				return
			end
			lastId = spotlight.id

			local bonusPct = math.round(Config.TwinPopBonus * 100)
			local isPopper = TwinPopMath.IsPopper(spotlight, player.UserId)
			local names = spotlight.names
			local showBanner = isPopper or names ~= ""

			local popperIds: { [number]: boolean } = {
				[spotlight.userIdA] = true,
				[spotlight.userIdB] = true,
			}

			if showBanner then
				if banner then
					banner:Destroy()
				end
				local message = Instance.new("TextLabel")
				banner = message
				message.LayoutOrder = 32
				message.Size = UDim2.new(1, 0, 0, 34)
				message.TextWrapped = true
				if isPopper then
					if names ~= "" then
						message.Text = string.format("TWIN POP! %s (+%d%%)", names, bonusPct)
					else
						message.Text = string.format("TWIN POP! (+%d%%)", bonusPct)
					end
				else
					message.Text = "Twin POP! " .. names
				end
				style(message)
				local limit = Instance.new("UISizeConstraint")
				limit.MaxSize = Vector2.new(360, 34)
				limit.Parent = message
				message.Parent = PopupQueue.TopBanners()
				task.delay(4, function()
					if banner == message then
						local fade = TweenService:Create(message, TweenInfo.new(0.35), {
							BackgroundTransparency = 1,
							TextTransparency = 1,
						})
						fade.Completed:Once(function()
							if banner == message then
								banner = nil
							end
							message:Destroy()
						end)
						fade:Play()
					end
				end)
			end

			for plot in plots do
				local blob = plot:FindFirstChild("Blob")
				local ownerId = blob and blob:GetAttribute("OwnerUserId")
				if
					blob
					and blob:IsA("Model")
					and typeof(ownerId) == "number"
					and popperIds[ownerId]
				then
					local center = blob:GetPivot().Position + Vector3.yAxis * 4
					confetti(center - Vector3.xAxis * 4)
					confetti(center + Vector3.xAxis * 4)
				end
			end
		end)
	end)
end

return table.freeze(FrenzyFx)
