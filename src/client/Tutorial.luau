--!strict

local Startup = require(script.Parent.Startup)
local PlotSigns = require(script.Parent.PlotSigns)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local player = Players.LocalPlayer
local Tutorial = {}
local started = false
local firstPopStepsOver = false
local guide = Config.Tutorial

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

function Tutorial.Init()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local gui =
			Startup.Wait(Startup.Wait(player, "PlayerGui", "Tutorial"), "BlobHUD", "Tutorial")
		if not gui or player:GetAttribute("TutorialDone") == true then
			firstPopStepsOver = true
			return
		end

		local banners = require(script.Parent.PopupQueue).TopBanners()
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

		local pickedUp = false
		while player:GetAttribute("TutorialDone") ~= true do
			local blob, spawn = PlotSigns.FindOwnPlot(player.UserId)
			local mouth = blob and blob:FindFirstChild("Mouth")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local goal = player:GetAttribute("PopMass") :: number?
			if
				spawn
				and mouth
				and mouth:IsA("BasePart")
				and root
				and root:IsA("BasePart")
				and goal
				and player:GetAttribute("TutorialDone") == false
			then
				local mass = player:GetAttribute("Mass") :: number? or 0
				local offset = mouth.Position - spawn.Position
				local direction = Vector3.new(offset.X, 0, offset.Z).Unit
				local pilePosition = spawn.Position
					+ direction * guide.PileOffset
					+ Vector3.yAxis * guide.PileLift
				pickedUp = pickedUp or (root.Position - pilePosition).Magnitude <= guide.PickupRange

				local step = Tutorial.Step(mass, goal, pickedUp)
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
					hint.Text = if input == Enum.PreferredInput.Touch
						then "FULL! Tap POP!"
						elseif input == Enum.PreferredInput.Gamepad then "FULL! Hold X to POP!"
						else "FULL! Hold E or click POP!"
				end

				from.WorldPosition = root.Position
				target.WorldPosition = if step == "Grab" then pilePosition else mouth.Position
				pile.Enabled = step == "Grab"
				beam.Enabled = step ~= "Pop"
				hint.Parent = banners
			else
				hint.Parent = nil
				beam.Enabled = false
				pile.Enabled = false
			end
			task.wait(guide.RefreshSeconds)
		end
		from:Destroy()
		target:Destroy()
		pile:Destroy()
		hint:Destroy()
		firstPopStepsOver = true
	end)
end

return table.freeze(Tutorial)
