--!strict

local Startup = require(script.Parent.Startup)
local PlotSigns = require(script.Parent.PlotSigns)
local PopImpact = require(script.Parent.Dopamine.PopImpact)
local SoundFx = require(script.Parent.SoundFx)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local player = Players.LocalPlayer
local Tutorial = {}
local started = false
local firstPopStepsOver = false
local guide = Config.Tutorial
local STEP_ORDER = table.freeze({ Grab = 1, Feed = 2, Pop = 3 })

-- PopupQueue asks this: no join card may open while the first-POP hints are running.
function Tutorial.BlocksPopups(): boolean
	return not firstPopStepsOver and player:GetAttribute("TutorialDone") ~= true
end

function Tutorial.Step(mass: number, goal: number, pickedUp: boolean): "Grab" | "Feed" | "Pop"
	if mass >= goal then
		return "Pop"
	end
	return if pickedUp or mass > 0 then "Feed" else "Grab"
end

local function findPlotPopPad(blob: Instance): BasePart?
	local plot = blob.Parent
	if not plot then
		return nil
	end
	for _, button in CollectionService:GetTagged("PopButton") do
		if button:IsA("BasePart") and button:IsDescendantOf(plot) then
			return button
		end
	end
	return nil
end

local function popPromptInRange(blob: Instance, root: BasePart): boolean
	if blob:GetAttribute("ReadyToPop") ~= true then
		return false
	end
	local pad = findPlotPopPad(blob)
	local prompt = pad and pad:FindFirstChild("BlobPopPrompt")
	if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled or not pad then
		return false
	end
	return (root.Position - pad.Position).Magnitude <= prompt.MaxActivationDistance
end

local function popHintText(inRange: boolean): string
	local input = UserInputService.PreferredInput
	if inRange then
		return if input == Enum.PreferredInput.Touch
			then "FULL! Tap POP!"
			elseif input == Enum.PreferredInput.Gamepad then "FULL! Hold X to POP!"
			else "FULL! Hold E or click POP!"
	end
	return if input == Enum.PreferredInput.Touch
		then "FULL! Walk to the yellow POP pad!"
		elseif input == Enum.PreferredInput.Gamepad then "FULL! Go to the yellow POP pad!"
		else "FULL! Go to the yellow POP pad!"
end

function Tutorial.Init()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local gui =
			Startup.Wait(Startup.Wait(player, "PlayerGui", "Tutorial"), "BlobHUD", "Tutorial")
		-- TutorialDone is nil until the profile loads; wait so veterans never enter the tutorial path.
		local loadDeadline = os.clock() + 20 -- same bound as Startup.Wait
		while player:GetAttribute("TutorialDone") == nil and os.clock() < loadDeadline do
			task.wait(0.1)
		end
		if not gui or player:GetAttribute("TutorialDone") ~= false then
			firstPopStepsOver = true
			return
		end

		local PopupQueue = require(script.Parent.PopupQueue)
		-- The Welcome card and the blob picker go first; the hints start after both close.
		while PopupQueue.IsQueued("Welcome") or PopupQueue.IsQueued("PickBlob") do
			task.wait(0.1)
		end
		local banners = PopupQueue.TopBanners()
		local hint = Instance.new("TextLabel")
		hint.LayoutOrder = 9
		hint.Size = UDim2.fromOffset(180, 34) -- fixed width so a 360 px phone keeps the Music button (x 276) clear
		hint.BackgroundColor3 = Color3.fromRGB(56, 44, 87)
		hint.TextColor3 = Color3.new(1, 1, 1)
		hint.TextStrokeColor3 = Color3.fromRGB(30, 24, 56)
		hint.TextStrokeTransparency = 0.35
		hint.Font = Enum.Font.GothamBold
		hint.TextScaled = true
		hint.TextWrapped = true -- two lines at 15 px instead of one squeezed line
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 15
		limit.MinTextSize = 12
		limit.Parent = hint

		local from = Instance.new("Attachment")
		from.Parent = workspace.Terrain
		local target = Instance.new("Attachment")
		target.Parent = workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = target
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 222, 96))
		beam.LightEmission = 0.6
		beam.Width0 = guide.BeamWidth
		beam.Width1 = 0
		beam.Enabled = false
		beam.Parent = target

		-- Apples are already equipped. Walking through this local marker only advances the hint.
		local pile = Instance.new("BillboardGui")
		pile.Size = UDim2.fromOffset(90, 34)
		pile.AlwaysOnTop = true
		pile.Enabled = false
		pile.ResetOnSpawn = false
		pile.Adornee = target
		pile.Parent = gui.Parent
		local apples = Instance.new("TextLabel")
		apples.Size = UDim2.fromScale(1, 1)
		apples.BackgroundTransparency = 1
		apples.Text = utf8.char(0x1F34E, 0x1F34E, 0x1F34E)
		apples.TextScaled = true
		apples.Parent = pile
		if not PopImpact.ReducedMotion() then
			TweenService:Create(
				pile,
				TweenInfo.new(
					guide.BobSeconds,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				),
				{ StudsOffsetWorldSpace = Vector3.new(0, guide.BobHeight, 0) }
			):Play()
		end

		-- Skip only hides the hints on this client. It grants nothing and sends nothing to the server.
		local skipped = false
		local skip = Instance.new("TextButton")
		skip.LayoutOrder = 10
		skip.Size = UDim2.fromOffset(72, 44)
		skip.BackgroundColor3 = hint.BackgroundColor3
		skip.BorderSizePixel = 0
		skip.Font = Enum.Font.GothamBold
		skip.Text = "Skip"
		skip.TextColor3 = Color3.new(1, 1, 1)
		skip.TextSize = 16
		skip.Activated:Connect(function()
			skipped = true
		end)

		local pickedUp = false
		local lastStep = 0
		while player:GetAttribute("TutorialDone") ~= true and not skipped do
			local blob, spawn = PlotSigns.FindOwnPlot(player.UserId)
			local mouth = blob and blob:FindFirstChild("Mouth")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local goal = player:GetAttribute("PopMass") :: number?
			if
				blob
				and spawn
				and mouth
				and mouth:IsA("BasePart")
				and root
				and root:IsA("BasePart")
				and goal
				and player:GetAttribute("TutorialDone") ~= true
			then
				local mass = player:GetAttribute("Mass") :: number? or 0
				local offset = mouth.Position - spawn.Position
				local direction = Vector3.new(offset.X, 0, offset.Z).Unit
				local pilePosition = spawn.Position
					+ direction * guide.PileOffset
					+ Vector3.yAxis * guide.PileLift
				pickedUp = pickedUp or (root.Position - pilePosition).Magnitude <= guide.PickupRange

				local step = Tutorial.Step(mass, goal, pickedUp)
				local stepIndex = STEP_ORDER[step]
				if lastStep > 0 and stepIndex > lastStep then
					SoundFx.CoinDing(stepIndex)
				end
				lastStep = math.max(lastStep, stepIndex)
				local popPad = if step == "Pop" then findPlotPopPad(blob) else nil
				local input = UserInputService.PreferredInput
				if step == "Grab" then
					hint.Text = "Grab food → throw it at your blob!"
				elseif step == "Feed" then
					local action = if (root.Position - mouth.Position).Magnitude
							> Config.FeedRange
						then "Walk closer to your blob!"
						elseif input == Enum.PreferredInput.Touch then "Tap THROW!"
						elseif input == Enum.PreferredInput.Gamepad then "Press RT to throw!"
						else "Click your blob to throw!"
					local tier = player:GetAttribute("Tier") :: number? or 1
					hint.Text = action
						.. "  "
						.. BlobMath.PopLabel(mass, tier, player:GetAttribute("BigBangs") :: number?)
				else
					hint.Text = popHintText(popPromptInRange(blob, root))
				end

				from.WorldPosition = root.Position
				if step == "Grab" then
					target.WorldPosition = pilePosition
				elseif step == "Pop" and popPad then
					target.WorldPosition = popPad.Position
				else
					target.WorldPosition = mouth.Position
				end
				pile.Enabled = step == "Grab"
				beam.Enabled = step ~= "Pop" or (popPad ~= nil and not popPromptInRange(blob, root))
				hint.Parent = banners
				skip.Parent = if lastStep > STEP_ORDER.Grab then banners else nil
			else
				hint.Parent = nil
				skip.Parent = nil
				beam.Enabled = false
				pile.Enabled = false
			end
			task.wait(guide.RefreshSeconds)
		end

		firstPopStepsOver = true
		from:Destroy()
		target:Destroy()
		pile:Destroy()
		skip:Destroy()
		if skipped then
			-- shortcut: local-only, so the next visit shows the tutorial again until the first POP; add a rate-limited server remote if players ask.
			player:SetAttribute("TutorialDone", true)
			hint:Destroy()
			return
		end

		local foodLevel = player:GetAttribute("FoodLevel") :: number? or 1
		local nextFood = Config.Foods[foodLevel + 1]
		local cash =
			Startup.Wait(Startup.Wait(player, "leaderstats", "Tutorial"), "Cash", "Tutorial")
		if
			nextFood
			and cash
			and cash:IsA("IntValue")
			and (player:GetAttribute("FoodLevel") :: number? or 1) <= foodLevel
		then
			-- Pointer at the top-right corner of UpgradesToggle (stays off Babies in the 2x2 grid).
			local toggle = gui and gui:FindFirstChild("UpgradesToggle", true)
			local upgradesArrow = Instance.new("TextLabel")
			upgradesArrow.Name = "TutorialArrow"
			upgradesArrow.AnchorPoint = Vector2.new(0.5, 0.5)
			upgradesArrow.Position = UDim2.new(1, -4, 0, 6)
			upgradesArrow.Size = UDim2.fromOffset(28, 28)
			upgradesArrow.BackgroundTransparency = 1
			upgradesArrow.Text = "👈"
			upgradesArrow.TextScaled = true
			upgradesArrow.ZIndex = if toggle and toggle:IsA("GuiObject")
				then toggle.ZIndex + 2
				else 1
			upgradesArrow.Visible = false
			upgradesArrow.Parent = toggle
			local buyDeadline = os.clock() + 45
			while
				os.clock() < buyDeadline
				and (player:GetAttribute("FoodLevel") :: number? or 1) <= foodLevel
			do
				local panel = gui:FindFirstChild("UpgradesPanel")
				local panelOpen = panel ~= nil and panel:IsA("GuiObject") and panel.Visible
				upgradesArrow.Visible = not panelOpen and cash.Value >= nextFood.Cost
				if cash.Value >= nextFood.Cost then
					hint.Text = "Buy " .. nextFood.Id .. " in Upgrades!"
				else
					hint.Text = string.format(
						"Earn %d coins for %s (%d/%d)",
						nextFood.Cost,
						nextFood.Id,
						cash.Value,
						nextFood.Cost
					)
				end
				hint.Parent = if panelOpen then nil else banners
				task.wait(0.25)
			end
			upgradesArrow:Destroy()
		end

		hint:Destroy()
	end)
end

return table.freeze(Tutorial)
