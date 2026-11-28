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

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

-- The sleeping Great Gloop breathes slowly. Visual only, so it runs on each client.
task.spawn(function()
	local map = workspace:WaitForChild("Map", 30)
	local gloop = map and map:WaitForChild("Gloop", 30)
	local body = gloop and gloop:WaitForChild("Body", 30)
	local mesh = body and body:WaitForChild("Mesh", 30)
	if mesh and mesh:IsA("SpecialMesh") then
		local breath =
			TweenInfo.new(2.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		TweenService:Create(mesh, breath, { Scale = Vector3.new(1.04, 1.02, 1.04) }):Play()
	end
end)

-- On spawn, look past your own blob toward the Gloop in the plaza.
local player = Players.LocalPlayer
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
			local offset = root.Position - plotSpawn.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude < 10 then
				local target = blob:GetPivot().Position
				local toBlob = target - root.Position
				local look = Vector3.new(toBlob.X, 0, toBlob.Z).Unit
				local cameraPosition = root.Position - look * 16 + Vector3.yAxis * 7
				local camera = workspace.CurrentCamera
				camera.CFrame = CFrame.lookAt(cameraPosition, target + Vector3.yAxis * 6)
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
