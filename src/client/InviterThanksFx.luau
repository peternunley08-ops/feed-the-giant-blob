--!strict
-- Banner when a referred friend gets their first POP (issue #150).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PopupQueue = require(script.Parent.PopupQueue)

local InviterThanksFx = {}

local function label(parent: Instance): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundColor3 = Color3.fromRGB(42, 92, 58)
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Active = false
	local corner = Instance.new("UICorner")
	corner.Parent = text
	text.Parent = parent
	return text
end

function InviterThanksFx.Init(lifetime: Instance)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "InviterThanks"
	screen.DisplayOrder = 6
	screen.ResetOnSpawn = false
	screen.Parent = playerGui

	local banner = label(PopupQueue.TopBanners())
	banner.LayoutOrder = 36
	banner.Size = UDim2.new(1, 0, 0, 40)
	banner.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(380, 44)
	limit.Parent = banner
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = banner
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 15
	textLimit.Parent = banner

	local toastId = 0
	local function show(message: string)
		toastId += 1
		local id = toastId
		banner.Text = message
		banner.Visible = true
		task.delay(Config.Referrals.InviterThanksToastSeconds, function()
			if screen.Parent and id == toastId then
				banner.Visible = false
			end
		end)
	end

	local initialId = player:GetAttribute("InviterThanksToastId")
	local lastId = if typeof(initialId) == "number" then initialId else 0
	if typeof(initialId) == "number" and initialId > 0 then
		local initialText = player:GetAttribute("InviterThanksToast")
		if typeof(initialText) == "string" and initialText ~= "" then
			show(initialText)
		end
	end
	local connection = player:GetAttributeChangedSignal("InviterThanksToastId"):Connect(function()
		local id = player:GetAttribute("InviterThanksToastId")
		if typeof(id) ~= "number" or id <= lastId then
			return
		end
		lastId = id
		task.defer(function()
			if not screen.Parent or id ~= player:GetAttribute("InviterThanksToastId") then
				return
			end
			local text = player:GetAttribute("InviterThanksToast")
			if typeof(text) == "string" and text ~= "" then
				show(text)
			end
		end)
	end)

	lifetime.Destroying:Once(function()
		connection:Disconnect()
		banner:Destroy()
		screen:Destroy()
	end)
end

return table.freeze(InviterThanksFx)
