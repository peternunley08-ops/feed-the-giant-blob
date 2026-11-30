--!strict

local HudController = require(script.Parent.HudController)
local Startup = require(script.Parent.Startup)
local SuperBite = require(script.Parent.Dopamine.SuperBite)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local player = Players.LocalPlayer
local Tutorial = {}
local started = false
-- True once the first-POP steps are over (or skipped), so join cards may open.
local firstPopStepsOver = false

-- PopupQueue asks this: no join card may open while the first-POP hints are running.
function Tutorial.BlocksPopups(): boolean
	return not firstPopStepsOver and player:GetAttribute("TutorialDone") ~= true
end

function Tutorial.Init()
	if started then
		return
	end
	started = true
	local function runSteps()
		local gui =
			Startup.Wait(Startup.Wait(player, "PlayerGui", "Tutorial"), "BlobHUD", "Tutorial")
		if not gui then
			return
		end
		local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "Tutorial")
		local done = Startup.Wait(remotes, RemoteNames.TutorialDone, "Tutorial")
		if not done or not done:IsA("RemoteEvent") then
			return
		end
		local thrown = Startup.Wait(remotes, RemoteNames.FoodThrown, "Tutorial")
		if not thrown or not thrown:IsA("RemoteEvent") then
			return
		end
		local cash =
			Startup.Wait(Startup.Wait(player, "leaderstats", "Tutorial"), "Cash", "Tutorial")
		if not cash or not cash:IsA("IntValue") then
			return
		end
		if player:GetAttribute("TutorialDone") == true then
			return
		end

		local banners = require(script.Parent.PopupQueue).TopBanners()
		local hint = Instance.new("TextLabel")
		hint.LayoutOrder = 9
		hint.Size = UDim2.new(1, 0, 0, 34)
		hint.BackgroundColor3 = Color3.fromRGB(56, 44, 87)
		hint.TextColor3 = Color3.new(1, 1, 1)
		hint.Font = Enum.Font.GothamBold
		hint.TextSize = 15
		hint.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 15
		limit.Parent = hint
		local sizeLimit = Instance.new("UISizeConstraint")
		sizeLimit.MaxSize = Vector2.new(400, 34)
		sizeLimit.Parent = hint
		local upgradesArrow = Instance.new("TextLabel")
		upgradesArrow.AnchorPoint = Vector2.new(0.5, 0)
		upgradesArrow.Position = UDim2.new(0.5, 0, 0, -6)
		upgradesArrow.Size = UDim2.fromOffset(12, 6)
		upgradesArrow.BackgroundColor3 = hint.BackgroundColor3
		upgradesArrow.BackgroundTransparency = 0
		upgradesArrow.BorderSizePixel = 0
		upgradesArrow.Text = utf8.char(0x25B2)
		upgradesArrow.TextColor3 = Color3.new(1, 1, 1)
		upgradesArrow.Font = Enum.Font.GothamBold
		upgradesArrow.TextSize = 8
		upgradesArrow.Visible = false
		local buyHintShowing = false
		local oddsHint: TextLabel? = nil
		local function isUpgradesPanelOpen(): boolean
			local panel = gui:FindFirstChild("UpgradesPanel")
			return panel ~= nil and panel:IsA("GuiObject") and panel.Visible
		end
		local function refreshVisibility()
			local isDone = player:GetAttribute("TutorialDone") == true
			hint.Visible = not isDone
			if oddsHint then
				oddsHint.Visible = not isDone
			end
			upgradesArrow.Visible = buyHintShowing and not isDone and not isUpgradesPanelOpen()
		end
		local visibilityConnection =
			player:GetAttributeChangedSignal("TutorialDone"):Connect(refreshVisibility)
		local panelConnection: RBXScriptConnection? = nil
		local function watchPanel(panel: Instance)
			if
				panelConnection ~= nil
				or panel.Name ~= "UpgradesPanel"
				or not panel:IsA("GuiObject")
			then
				return
			end
			panelConnection = panel:GetPropertyChangedSignal("Visible"):Connect(refreshVisibility)
		end
		local existingPanel = gui:FindFirstChild("UpgradesPanel")
		if existingPanel then
			watchPanel(existingPanel)
		end
		local panelAddedConnection = gui.ChildAdded:Connect(function(child: Instance)
			watchPanel(child)
			refreshVisibility()
		end)
		refreshVisibility()
		local deadline = os.clock() + Config.TutorialReachBlobSeconds
		while os.clock() < deadline and player:GetAttribute("TutorialDone") ~= true do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local body = HudController.FindBlob(player)
			if root and root:IsA("BasePart") and body then
				local blob = body.Parent
				local mouth = blob and blob:FindFirstChild("Mouth")
				local target = if mouth and mouth:IsA("BasePart") then mouth else body
				if (target.Position - root.Position).Magnitude <= Config.FeedRange then
					break
				end
			end
			if hint.Parent == nil then
				hint.Text = "Heading to your blob!"
				hint.Parent = banners
			end
			task.wait(0.1)
		end
		upgradesArrow.Parent = hint

		local fed = false
		local connection = thrown.OnClientEvent:Connect(function(thrower: Player, owner: Player)
			if thrower == player and owner == player then
				fed = true
			end
		end)
		local foodLevel = player:GetAttribute("FoodLevel") :: number? or 1
		local food = Config.Foods[foodLevel + 1]
		local pops = player:GetAttribute("Pops") :: number? or 0
		-- Shows one step. A step whose goal is already met is skipped. Once the goal is met
		-- the hint is latched: it stops re-rendering (so it never shows an older instruction)
		-- and the step ends after minSeconds.
		local function show(
			message: string | () -> string,
			seconds: number,
			advanced: () -> boolean,
			minSeconds: number?
		)
			if player:GetAttribute("TutorialDone") == true or advanced() then
				return
			end
			local holdSeconds = minSeconds or Config.TutorialMinHintSeconds
			local function render()
				hint.Text = if type(message) == "function" then message() else message
			end
			render()
			hint.Parent = banners
			local start = os.clock()
			local latched = false
			repeat
				task.wait(0.1)
				latched = latched or advanced()
				if not latched then
					render()
				end
				local elapsed = os.clock() - start
			until player:GetAttribute("TutorialDone") == true
				or elapsed >= seconds
				or (latched and elapsed >= holdSeconds)
		end

		local throwHint = "Click to throw food at your blob!"
		if UserInputService.TouchEnabled then
			throwHint = if UserInputService.MouseEnabled
				then "Click your blob or tap THROW!"
				else "Tap THROW to feed your blob!"
		elseif UserInputService.GamepadEnabled and not UserInputService.MouseEnabled then
			throwHint = "Press the right trigger to throw food!"
		end
		if Config.Dopamine.Enabled and player:GetAttribute("TutorialDone") ~= true and not fed then
			local pill = Instance.new("TextLabel")
			pill.Name = "SuperBiteOdds"
			pill.LayoutOrder = 10
			pill.Size = UDim2.new(1, 0, 0, 26)
			pill.BackgroundColor3 = Color3.fromRGB(44, 34, 72)
			pill.TextColor3 = Config.Dopamine.CritColor
			pill.Font = Enum.Font.GothamBold
			pill.Text = SuperBite.HelpText()
			pill.TextScaled = true
			pill.TextWrapped = true
			local oddsTextLimit = Instance.new("UITextSizeConstraint")
			oddsTextLimit.MaxTextSize = 13
			oddsTextLimit.Parent = pill
			local oddsSizeLimit = Instance.new("UISizeConstraint")
			oddsSizeLimit.MaxSize = Vector2.new(400, 26)
			oddsSizeLimit.Parent = pill
			local oddsPadding = Instance.new("UIPadding")
			oddsPadding.PaddingLeft = UDim.new(0, 8)
			oddsPadding.PaddingRight = UDim.new(0, 8)
			oddsPadding.Parent = pill
			pill.Parent = banners
			oddsHint = pill
			refreshVisibility()
		end
		show(throwHint, Config.TutorialThrowSeconds, function()
			return fed
		end)
		if oddsHint then
			oddsHint:Destroy()
			oddsHint = nil
		end
		connection:Disconnect()

		local function popped(): boolean
			return (player:GetAttribute("Pops") :: number? or 0) > pops
		end
		local function full(): boolean
			local goal = player:GetAttribute("PopMass") :: number?
			return goal ~= nil and (player:GetAttribute("Mass") :: number? or 0) >= goal
		end
		-- The server decides mass and pops; these hints only read the replicated attributes.
		show(
			function(): string
				local mass = player:GetAttribute("Mass") :: number? or 0
				local tier = player:GetAttribute("Tier") :: number? or 1
				return "Chomp! Keep feeding: "
					.. BlobMath.PopLabel(mass, tier, player:GetAttribute("BigBangs") :: number?)
			end,
			Config.TutorialBarSeconds,
			function()
				return full() or popped()
			end
		)
		local popHint = "It's FULL! Go to the pad and click POP!"
		if UserInputService.TouchEnabled then
			popHint = "It's FULL! Go to the pad and tap POP!"
		elseif UserInputService.GamepadEnabled and not UserInputService.MouseEnabled then
			popHint = "It's FULL! Go to the pad and hold X to POP!"
		end
		-- Watches Pops, so a POP mid-hint counts, and ends the step at once (no min hold).
		show(function(): string
			if popped() then
				return "POP! Nice!"
			elseif full() then
				return popHint
			end
			return "Fill the bar, then POP it!"
		end, Config.TutorialPopSeconds, popped, 0)
		firstPopStepsOver = true

		local function boughtFood(): boolean
			return (player:GetAttribute("FoodLevel") :: number? or 1) > foodLevel
		end
		if food and not boughtFood() then
			buyHintShowing = true
			refreshVisibility()
			local nextFood = food
			local coins = cash :: IntValue
			local function buyMessage(): string
				if coins.Value >= nextFood.Cost then
					return "Buy " .. nextFood.Id .. " in Upgrades!"
				end
				return "Earn "
					.. nextFood.Cost
					.. " coins for "
					.. nextFood.Id
					.. ": "
					.. coins.Value
					.. "/"
					.. nextFood.Cost
			end
			show(buyMessage, Config.TutorialBuySeconds, boughtFood, 0)
			buyHintShowing = false
			refreshVisibility()
		end
		show("Friends can feed your blob too!", Config.TutorialFriendsSeconds, function()
			return false
		end)
		visibilityConnection:Disconnect()
		panelAddedConnection:Disconnect()
		if panelConnection then
			panelConnection:Disconnect()
		end
		hint:Destroy()
		upgradesArrow:Destroy()
		if player:GetAttribute("TutorialDone") ~= true then
			done:FireServer()
		end
	end
	task.spawn(function()
		local ok, err = pcall(runSteps)
		if not ok then
			warn("Tutorial stopped early:", err)
		end
		firstPopStepsOver = true
	end)
end

return table.freeze(Tutorial)
