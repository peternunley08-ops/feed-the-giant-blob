--!strict
-- All-year Worlds builder + coin gates (issues #301, #321).

local Startup = require(script.Parent.Startup)
local CandyCliffs = require(script.Parent.CandyCliffs)
local HillsideLodge = require(script.Parent.HillsideLodge)
local SkyIslands = require(script.Parent.SkyIslands)
local WorldGates = require(script.Parent.WorldGates)

local map = Startup.Wait(workspace, "Map", "WorldGatesInit")
local ground = if map then map:FindFirstChild("Ground") else nil

local worldsFolder = Instance.new("Folder")
worldsFolder.Name = "WorldZones"
worldsFolder.Parent = workspace

task.spawn(SkyIslands.build, worldsFolder)
task.spawn(HillsideLodge.start, worldsFolder, ground)
task.spawn(CandyCliffs.build, worldsFolder, ground)
WorldGates.Init()
