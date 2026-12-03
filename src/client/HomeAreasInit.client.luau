--!strict
-- Builds the home map areas (issue #337) on each client, all year. Rewards are server-side.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AreaKit = require(script.Parent.AreaKit)
local Startup = require(script.Parent.Startup)
local Config = require(ReplicatedStorage.Shared.Config)

local BUILDERS: { [string]: (AreaKit.Kit) -> () } = {
	BlobDiner = require(script.Parent.HomeAreas.BlobDiner),
	BounceGarden = require(script.Parent.HomeAreas.BounceGarden),
	BandStage = require(script.Parent.HomeAreas.BandStage),
	BlobNursery = require(script.Parent.HomeAreas.BlobNursery),
	TeamPicnic = require(script.Parent.HomeAreas.TeamPicnic),
	GooFountain = require(script.Parent.HomeAreas.GooFountain),
	PaintWall = require(script.Parent.HomeAreas.PaintWall),
	BlobArena = require(script.Parent.HomeAreas.BlobArena),
	BuildersYard = require(script.Parent.HomeAreas.BuildersYard),
	SlimeLab = require(script.Parent.HomeAreas.SlimeLab),
	SplashPad = require(script.Parent.HomeAreas.SplashPad),
	StarLookout = require(script.Parent.HomeAreas.StarLookout),
	BerryGarden = require(script.Parent.HomeAreas.BerryGarden),
	GooGolf = require(script.Parent.HomeAreas.GooGolf),
	RaceTrack = require(script.Parent.HomeAreas.RaceTrack),
	LookoutTower = require(script.Parent.HomeAreas.LookoutTower),
	StoryCircle = require(script.Parent.HomeAreas.StoryCircle),
	HedgeMaze = require(script.Parent.HomeAreas.HedgeMaze),
}

local map = Startup.Wait(workspace, "Map", "HomeAreasInit")
local ground = map and Startup.Wait(map, "Ground", "HomeAreasInit")
if not ground then
	return
end

local folder = Instance.new("Folder")
folder.Name = "HomeAreas"
folder.Parent = workspace
for _, area in Config.HomeAreas.List do
	local build = BUILDERS[area.Id]
	if build then
		build(AreaKit.new(area, folder, { workspace.Terrain, ground }))
		task.wait() -- spread the part creation over a few frames
	else
		warn("HomeAreasInit: no builder for " .. area.Id)
	end
end
