--!strict
-- Dress picker rows (#361) for one baby in the Babies panel. Each slot its rarity allows is a
-- button showing "Slot: choice"; a tap asks the server for the next choice. The server checks
-- ownership and rarity again and publishes BabyOutfitsJson, which redraws these rows.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BabyDress = require(ReplicatedStorage.Shared.BabyDress)
local Config = require(ReplicatedStorage.Shared.Config)
local UiStyle = require(script.Parent.UiStyle)

local SLOT_NAMES: { [string]: string } = {
	Hat = "Hat",
	Face = "Face",
	Back = "Back",
	Tint = "Colour",
	Sparkle = "Sparkle",
	Leash = "Leash",
	NamePrefix = "Name 1",
	NameSuffix = "Name 2",
}
local ROW_HEIGHT = 36

local function ownsHat(): (string) -> boolean
	local owned: { [string]: boolean } = {}
	local list = Players.LocalPlayer:GetAttribute("Cosmetics")
	if typeof(list) == "string" then
		for id in string.gmatch(list, "[^,]+") do
			owned[id] = true
		end
	end
	return function(id: string): boolean
		for _, hat in Config.Wardrobe.Hats do
			if hat.Id == id then
				return hat.Free == true or owned[id] == true
			end
		end
		return false
	end
end

local function outfitOf(id: string): BabyDress.Outfit
	local raw = Players.LocalPlayer:GetAttribute("BabyOutfitsJson")
	if typeof(raw) == "string" then
		local ok, all = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(all) == "table" and typeof(all[id]) == "table" then
			return all[id]
		end
	end
	return {}
end

-- The choice after the current one, wrapping back to "none".
local function nextValue(options: { any }, current: any): any
	local at = table.find(options, current) or 1
	return options[at % #options + 1]
end

local BabyDressUI = {}

function BabyDressUI.Rows(
	parent: Instance,
	baby: { InstanceId: string, Rarity: string },
	order: number,
	remote: RemoteEvent
)
	local owns = ownsHat()
	local outfit = outfitOf(baby.InstanceId)
	for i, slot in Config.BabyDress.Slots[baby.Rarity] or {} do
		local options = BabyDress.Options(slot, owns)
		local current = outfit[slot]
		if current == nil then
			current = options[1]
		end
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(1, -24, 0, ROW_HEIGHT)
		button.Font = Enum.Font.GothamBold
		button.TextSize = 14
		button.Text = ("%s: %s"):format(SLOT_NAMES[slot] or slot, BabyDress.Label(slot, current))
		button.LayoutOrder = order + i
		UiStyle.Candy(button, "pink")
		button.Parent = parent
		button.Activated:Connect(function()
			if #options > 1 then
				remote:FireServer(baby.InstanceId, slot, nextValue(options, current))
			end
		end)
	end
end

return table.freeze(BabyDressUI)
