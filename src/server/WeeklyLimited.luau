--!strict
-- Weekly Limited Blob: one Wardrobe item is "Limited this week". A player earns it free by
-- POPping Config.WeeklyLimited.PopsNeeded times before the week turns over (Saturday 9 AM PT).
-- The server counts the POPs and grants the item through Wardrobe.Grant (saved in PlayerData).
-- Player attributes for the Wardrobe label: LimitedName and LimitedId (strings), LimitedPops (number).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WeeklyLimitedMath = require(ReplicatedStorage.Shared.WeeklyLimitedMath)
local SafeTick = require(script.Parent.SafeTick)
local PlayerData = require(script.Parent.PlayerData)
local Wardrobe = require(script.Parent.Wardrobe)

local settings = Config.WeeklyLimited

local WeeklyLimited = {}

local function currentItem(): (number, { Id: string, Name: string })
	local weekId = WeeklyLimitedMath.WeekId(workspace:GetServerTimeNow(), Config.LiveOps.UpdateTime)
	local id = WeeklyLimitedMath.ItemFor(weekId, settings.Rotation)
	for _, items in { Config.Wardrobe.Hats, Config.Wardrobe.Themes } do
		for _, item in items do
			if item.Id == id then
				return weekId, item
			end
		end
	end
	return weekId, { Id = id, Name = id } -- not a Wardrobe item: Grant refuses it, the label still shows
end

-- Starts the new week's count at 0 and publishes what the Wardrobe label shows.
local function sync(player: Player, data: PlayerData.Data): (string, number)
	local weekId, item = currentItem()
	data.WeeklyLimitedPops =
		WeeklyLimitedMath.PopsThisWeek(data.WeeklyLimitedWeek, data.WeeklyLimitedPops, weekId)
	data.WeeklyLimitedWeek = weekId
	player:SetAttribute("LimitedName", item.Name)
	player:SetAttribute("LimitedId", item.Id)
	player:SetAttribute("LimitedPops", data.WeeklyLimitedPops)
	return item.Id, data.WeeklyLimitedPops
end

-- Called by Blobs after each POP is counted.
function WeeklyLimited.OnPop(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local id, pops = sync(player, data)
	if pops >= settings.PopsNeeded then
		return -- Already earned this week; the grant below ran on the POP that reached it.
	end
	data.WeeklyLimitedPops = pops + 1
	player:SetAttribute("LimitedPops", data.WeeklyLimitedPops)
	if data.WeeklyLimitedPops >= settings.PopsNeeded then
		Wardrobe.Grant(player, id)
	end
end

function WeeklyLimited.Init()
	local function refresh(player: Player)
		local data = PlayerData.Get(player)
		if data then
			sync(player, data)
		end
	end
	PlayerData.ProfileLoaded:Connect(refresh)
	for _, player in Players:GetPlayers() do
		refresh(player)
	end
	-- Players who stay on across the Saturday reset get the new item and a fresh count.
	task.spawn(function()
		while true do
			task.wait(settings.RefreshSeconds)
			SafeTick.Run("WeeklyLimited", function()
				for _, player in Players:GetPlayers() do
					refresh(player)
				end
			end)
		end
	end)
end

return table.freeze(WeeklyLimited)
