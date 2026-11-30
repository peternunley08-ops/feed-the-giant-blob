--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdventMath = require(ReplicatedStorage.Shared.AdventMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Startup = require(script.Parent.Startup)

local GOLD = Color3.fromRGB(255, 218, 105)
local PINE = Color3.fromRGB(20, 83, 68)
local RED = Color3.fromRGB(145, 38, 53)
local LOCKED = Color3.fromRGB(70, 79, 86)
local AdventBoard = {}

function AdventBoard.mount(village: Folder, arch: CFrame)
	local player = Players.LocalPlayer
	local playerGui = Startup.Wait(player, "PlayerGui", "AdventBoard")
	local remotes = Startup.Wait(ReplicatedStorage, "Remotes", "AdventBoard")
	local remote = remotes and Startup.Wait(remotes, RemoteNames.ClaimAdvent, "AdventBoard")
	if not playerGui or not remote or not remote:IsA("RemoteEvent") then
		return
	end

	local panel = Instance.new("Part")
	panel.Name = "AdventBoard"
	panel.Size = Vector3.new(7, 6, 0.25)
	panel.CFrame = arch * CFrame.new(9, 3.6, 0.9)
	panel.Anchored = true
	panel.CanCollide = false
	panel.CanTouch = false
	panel.CastShadow = false
	panel.Color = PINE
	panel.Transparency = 1
	panel.CanQuery = false
	panel.Parent = village

	local board = Instance.new("SurfaceGui")
	board.Name = "VillageAdvent"
	board.Adornee = panel
	board.Face = Enum.NormalId.Back
	board.LightInfluence = 0
	board.Active = true
	board.ResetOnSpawn = false
	board.Enabled = false
	board.Parent = playerGui

	local claimDay: number? = nil
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open Today's Door"
	prompt.ObjectText = "Blobmas Advent"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = panel
	prompt.Triggered:Connect(function()
		if claimDay then
			remote:FireServer(claimDay)
		end
	end)

	local function button(text: string, position: UDim2, size: UDim2): TextButton
		local tile = Instance.new("TextButton")
		tile.Position = position
		tile.Size = size
		tile.Text = text
		tile.TextColor3 = Color3.new(1, 1, 1)
		tile.TextScaled = true
		tile.Font = Enum.Font.FredokaOne
		tile.BorderSizePixel = 0
		tile.Parent = board
		return tile
	end

	local heading =
		button("Blobmas Advent", UDim2.fromScale(0.03, 0.02), UDim2.fromScale(0.94, 0.12))
	heading.Interactable = false
	heading.BackgroundTransparency = 1
	local doors: { TextButton } = {}
	for door = 1, AdventMath.GiftDay - 1 do
		local column, row = (door - 1) % 6, math.floor((door - 1) / 6)
		local tile = button(
			tostring(door),
			UDim2.fromScale(0.03 + column * 0.16, 0.16 + row * 0.16),
			UDim2.fromScale(0.14, 0.14)
		)
		doors[door] = tile
		tile.Activated:Connect(function()
			remote:FireServer(door)
		end)
	end
	local gift = button("Dec 25 Gift", UDim2.fromScale(0.03, 0.82), UDim2.fromScale(0.94, 0.15))
	gift.Activated:Connect(function()
		remote:FireServer(AdventMath.GiftDay)
	end)

	local toastGui = Instance.new("ScreenGui")
	toastGui.Name = "AdventReward"
	toastGui.ResetOnSpawn = false
	toastGui.Parent = playerGui
	local toast = Instance.new("TextLabel")
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.fromScale(0.5, 0.14)
	toast.Size = UDim2.fromScale(0.64, 0.07)
	toast.BackgroundColor3 = PINE
	toast.TextColor3 = GOLD
	toast.TextScaled = true
	toast.Font = Enum.Font.FredokaOne
	toast.Visible = false
	toast.Parent = toastGui

	local toastVersion = 0
	local rewarded = remote.OnClientEvent:Connect(function(day: number)
		local coins, cosmetic = AdventMath.Reward(day)
		local text = ("+%d coins"):format(coins or 0)
		for _, hat in Config.Wardrobe.Hats do
			if hat.Id == cosmetic then
				text ..= "  •  " .. hat.Name
				break
			end
		end
		toast.Text = text
		toast.Visible = true
		toastVersion += 1
		local version = toastVersion
		task.delay(Config.Season.Advent.ToastSeconds, function()
			if version == toastVersion then
				toast.Visible = false
			end
		end)
	end)

	local function refresh()
		local testTime = if RunService:IsStudio()
			then workspace:GetAttribute("StudioAdventTime")
			else nil
		local year, day = AdventMath.Date(
			if typeof(testTime) == "number"
				then testTime
				else math.floor(workspace:GetServerTimeNow())
		)
		board.Enabled = day ~= nil
		panel.Transparency = if board.Enabled then 0 else 1
		panel.CanQuery = board.Enabled
		if not day then
			claimDay = nil
			prompt.Enabled = false
			return
		end
		local savedYear = player:GetAttribute("AdventYear")
		local savedMask = player:GetAttribute("AdventMask")
		local mask = if savedYear == year and typeof(savedMask) == "number" then savedMask else 0
		local claimed = savedYear == year and player:GetAttribute("AdventGiftClaimed") == true
		local ready = typeof(savedYear) == "number" and savedYear <= year

		for door, tile in doors do
			local opened = AdventMath.IsOpened(mask, door)
			local available = ready and day == door and not opened
			tile.Text = if opened
				then "★ " .. door
				elseif available then door .. "\nToday"
				else tostring(door)
			tile.BackgroundColor3 = if available then GOLD elseif opened then RED else LOCKED
			tile.TextColor3 = if available then PINE else Color3.new(1, 1, 1)
			tile.Interactable = available
		end
		local available = ready and AdventMath.CanClaimGift(day, mask, claimed)
		gift.Text = if claimed
			then "★ Dec 25 Gift"
			elseif available then "Open Dec 25 Gift"
			else "Dec 25 Gift"
		gift.BackgroundColor3 = if available then GOLD elseif claimed then RED else LOCKED
		gift.TextColor3 = if available then PINE else Color3.new(1, 1, 1)
		gift.Interactable = available

		local today = if day == AdventMath.GiftDay then gift else doors[day]
		claimDay = if today and today.Interactable then day else nil
		prompt.ActionText = if day == AdventMath.GiftDay
			then "Open Dec 25 Gift"
			else "Open Today's Door"
		prompt.Enabled = claimDay ~= nil
	end

	task.spawn(function()
		while panel:IsDescendantOf(workspace) do
			refresh()
			task.wait(Config.Season.Advent.RefreshSeconds)
		end
		rewarded:Disconnect()
		board:Destroy()
		toastGui:Destroy()
	end)
end

return table.freeze(AdventBoard)
