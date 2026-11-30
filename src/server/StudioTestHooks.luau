--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Babies = require(script.Parent.Babies)
local Drops = require(script.Parent.Drops)
local GreatGloop = require(script.Parent.GreatGloop)
local LiveOps = require(script.Parent.LiveOps)
local VillageTree = require(script.Parent.VillageTree)
local Weather = require(script.Parent.Weather)

local StudioTestHooks = {}

local function watch(instance: Instance, attribute: string, trigger: (any) -> ())
	local function consume()
		local value = instance:GetAttribute(attribute)
		if value ~= nil then
			instance:SetAttribute(attribute, nil)
			trigger(value)
		end
	end
	instance:GetAttributeChangedSignal(attribute):Connect(consume)
	consume()
end

local function watchPlayer(player: Player)
	watch(player, "TestHatchEgg", function(value)
		if value == true and not Babies.StudioHatchEgg(player) then
			warn("[StudioTestHooks] Hatch needs a loaded profile and space for another egg.")
		end
	end)
	watch(player, "TestDropNow", function(value)
		if value == true and not Drops.StudioDropNow(player) then
			warn(
				"[StudioTestHooks] No room for a surprise drop. Check the plot and existing drops."
			)
		end
	end)
end

function StudioTestHooks.Init()
	if not RunService:IsStudio() then
		return
	end

	local server = script.Parent
	watch(server, "TestAdventTime", function(value)
		if value == false then
			workspace:SetAttribute("StudioAdventTime", nil)
		elseif
			typeof(value) == "number"
			and value % 1 == 0
			and value >= 0
			and value < 253402300800
		then
			workspace:SetAttribute("StudioAdventTime", value)
		else
			warn(
				"[StudioTestHooks] Use a whole UTC Unix timestamp, or false to reset the advent date."
			)
		end
	end)
	watch(server, "TestWeather", function(value)
		if value ~= false and (typeof(value) ~= "string" or not Weather.StudioStart(value)) then
			warn("[StudioTestHooks] Use a weather name or ID from Config.WeatherTypes.")
		end
	end)
	watch(server, "TestFeast", function(value)
		if value == true then
			LiveOps.StudioFeast()
		end
	end)
	watch(server, "TestWakeGloop", function(value)
		if value == true and not GreatGloop.WakeNow() then
			warn("[StudioTestHooks] Wait until the Great Gloop is sleeping.")
		end
	end)
	watch(server, "TestVillageTreeThrows", function(value)
		if typeof(value) == "number" and not VillageTree.StudioAddThrows(value) then
			warn("[StudioTestHooks] Set TestVillageTreeThrows to a positive throw count.")
		end
	end)

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return table.freeze(StudioTestHooks)
