--!strict
-- All-year Worlds builder + coin gates (issues #301, #321, #332).

local Startup = require(script.Parent.Startup)
local BubbleLagoon = require(script.Parent.BubbleLagoon)
local CandyCliffs = require(script.Parent.CandyCliffs)
local HillsideLodge = require(script.Parent.HillsideLodge)
local SkyIslands = require(script.Parent.SkyIslands)
local WorldGates = require(script.Parent.WorldGates)

local map = Startup.Wait(workspace, "Map", "WorldGatesInit")
local ground = Startup.Wait(map, "Ground", "WorldGatesInit")

local worldsFolder = Instance.new("Folder")
worldsFolder.Name = "WorldZones"
worldsFolder.Parent = workspace

task.spawn(SkyIslands.build, worldsFolder)
task.spawn(HillsideLodge.start, worldsFolder, ground)
task.spawn(CandyCliffs.build, worldsFolder, ground)
task.spawn(BubbleLagoon.build, worldsFolder, ground)
WorldGates.Init()
