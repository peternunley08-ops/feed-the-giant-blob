--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Settings = Config.Dopamine
local PopImpact = {}
local cancelPunch: (() -> ())? = nil
local lastFlash = -math.huge

function PopImpact.ReducedMotion(): boolean
	local ok, value = pcall(function(): any
		local gameSettings: any = UserSettings():GetService("UserGameSettings")
		return gameSettings.ReducedMotion
	end)
	return ok and value == true
end

local function punch(camera: Camera)
	if cancelPunch then
		cancelPunch()
	end
	local original = camera.FieldOfView
	local peak = math.min(original + Settings.FovKick, Settings.FovLimit)
	local zoomIn =
		TweenService:Create(camera, TweenInfo.new(Settings.FovIn), { FieldOfView = peak })
	local zoomOut =
		TweenService:Create(camera, TweenInfo.new(Settings.FovOut), { FieldOfView = original })
	local connections: { RBXScriptConnection } = {}

	local function restore()
		if cancelPunch ~= restore then
			return
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		zoomIn:Cancel()
		zoomOut:Cancel()
		camera.FieldOfView = original
		cancelPunch = nil
	end

	cancelPunch = restore
	table.insert(
		connections,
		zoomIn.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and cancelPunch == restore then
				zoomOut:Play()
			end
		end)
	)
	table.insert(connections, zoomOut.Completed:Connect(restore))
	table.insert(connections, Players.LocalPlayer.CharacterRemoving:Connect(restore))
	table.insert(connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(restore))
	zoomIn:Play()
end

function PopImpact.Play()
	if not Config.MegaPop.ShakeEnabled or PopImpact.ReducedMotion() then
		return
	end
	local camera = workspace.CurrentCamera
	if camera then
		punch(camera)
	end
	local now = os.clock()
	if now - lastFlash >= Settings.FlashInterval then
		lastFlash = now
		local flash = Instance.new("ColorCorrectionEffect")
		flash.Name = "PopImpact"
		flash.Brightness = Settings.FlashBrightness
		flash.Parent = Lighting
		local fade =
			TweenService:Create(flash, TweenInfo.new(Settings.FlashSeconds), { Brightness = 0 })
		fade:Play()
		task.delay(Settings.FlashSeconds, function()
			flash:Destroy()
		end)
	end
end

return table.freeze(PopImpact)
