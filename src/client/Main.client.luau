--!strict
-- Client entry point: UI, input, effects, sounds.
-- The client never changes money or items. It asks the server through RemoteEvents,
-- and the server decides.

local HudController = require(script.Parent.HudController)
HudController.Init()

local SoundFx = require(script.Parent.SoundFx)
SoundFx.Init()

local ThrowController = require(script.Parent.ThrowController)
local BlobLife = require(script.Parent.BlobLife)
local FoodFx = require(script.Parent.FoodFx)
local UpgradeUI = require(script.Parent.UpgradeUI)
local PopFx = require(script.Parent.PopFx)
local Tutorial = require(script.Parent.Tutorial)
local StoreUI = require(script.Parent.StoreUI)
local BlobDex = require(script.Parent.BlobDex)

local PlotSigns = require(script.Parent.PlotSigns)

ThrowController.Init()
BlobLife.Init()
FoodFx.Init()
UpgradeUI.Init()
PopFx.Init()
Tutorial.Init()
StoreUI.Init()
BlobDex.Init()
PlotSigns.Init()
-- Settings panel (issue #275): gear button with saved volume sliders and Reduced Motion.
require(script.Parent.SettingsUI).Init()
-- Worlds travel panel (issue #333): Go to any owned world from the dock More list.
require(script.Parent.WorldTravelUI).Init()
-- Daily Task Board (issue #298): 3 daily tasks + free egg + active goal tracker.
require(script.Parent.TaskBoardUI).Init()
-- Goal arrow (issue #335): cyan 3D arrow pointing at the current goal (Settings toggle).
task.spawn(require(script.Parent.GoalArrow).Init)
-- Picture boards + plaza props (issue #335); waits for the world gates, so it runs on its own thread.
task.spawn(require(script.Parent.MapBoards).Init)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

-- The Great Gloop breathes, wakes and POPs in GloopFx (GloopFxInit.client.luau).

-- On spawn, look past your own blob toward the Gloop in the plaza.
local player = Players.LocalPlayer
player.CameraMinZoomDistance = Config.CameraMinZoom
local function faceBlobOnSpawn(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 15)
	if not root or not root:IsA("BasePart") then
		return
	end
	-- Wait for the server to give us a plot and move us onto its spawn.
	for _ = 1, 100 do
		if player.Character ~= character then
			return
		end
		local blob, plotSpawn = PlotSigns.FindOwnPlot(player.UserId)
		if blob and plotSpawn then
			local towardBlob = blob:GetPivot().Position - plotSpawn.Position
			local look = Vector3.new(towardBlob.X, 0, towardBlob.Z).Unit
			local firstPlay = player:GetAttribute("TutorialDone") == false
			local spawnAdvance = if firstPlay then Config.Tutorial.SpawnAdvance else 0
			local offset = root.Position - (plotSpawn.Position + look * spawnAdvance)
			if Vector3.new(offset.X, 0, offset.Z).Magnitude < 10 then
				local cameraPosition = root.Position - look * 16 + Vector3.yAxis * 7
				local camera = workspace.CurrentCamera
				if camera and camera.CameraType == Enum.CameraType.Custom then
					local focusHeight = if firstPlay then Config.Tutorial.SpawnFocusHeight else 2
					local focus = root.Position + Vector3.yAxis * focusHeight
					camera.CFrame = CFrame.lookAt(cameraPosition, focus)
					camera.Focus = CFrame.new(focus)
				end
				return
			end
		end
		task.wait(0.1)
	end
end
player.CharacterAdded:Connect(faceBlobOnSpawn)
if player.Character then
	task.spawn(faceBlobOnSpawn, player.Character)
end
require(script.Parent.InvitePrompt).Init()

warn("Feed the Giant Blob client started.")
