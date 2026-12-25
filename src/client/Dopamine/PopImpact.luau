--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Settings = Config.Dopamine
local PopImpact = {}
local cancelEffect: (() -> ())? = nil
local lastFlash = -math.huge
local systemReduced, systemReadAt = false, -math.huge

function PopImpact.ReducedMotion(): boolean
	-- The saved Settings panel toggle (issue #275), else the Roblox system setting.
	if Players.LocalPlayer:GetAttribute("ReducedMotion") == true then
		return true
	end
	-- Effects ask many times a frame, so the system setting is read once a second.
	local now = os.clock()
	if now - systemReadAt >= 1 then
		systemReadAt = now
		local ok, value = pcall(function(): any
			local gameSettings: any = UserSettings():GetService("UserGameSettings")
			return gameSettings.ReducedMotion
		end)
		systemReduced = ok and value == true
	end
	return systemReduced
end

function PopImpact.Play()
	if not Settings.Enabled or not Config.MegaPop.ShakeEnabled then
		return
	end
	local reduced = PopImpact.ReducedMotion()
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not character.Parent or not humanoid or humanoid.Health <= 0 then
		return
	end
	if cancelEffect then
		cancelEffect()
	end

	local camera = workspace.CurrentCamera
	local original = if camera then camera.FieldOfView else 70
	local zoomIn: Tween? = nil
	local zoomOut: Tween? = nil
	local fovActive = false
	local flash: ColorCorrectionEffect? = nil
	local fade: Tween? = nil
	local connections: { RBXScriptConnection } = {}

	local function clearFlash()
		if fade then
			fade:Cancel()
			fade = nil
		end
		if flash then
			flash.Brightness = 0
			flash:Destroy()
			flash = nil
		end
	end

	local function restore()
		if cancelEffect ~= restore then
			return
		end
		cancelEffect = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		if zoomIn then
			zoomIn:Cancel()
			zoomIn = nil
		end
		if zoomOut then
			zoomOut:Cancel()
			zoomOut = nil
		end
		if camera and fovActive then
			camera.FieldOfView = original
		end
		fovActive = false
		clearFlash()
	end

	cancelEffect = restore
	table.insert(connections, humanoid.Died:Connect(restore))
	table.insert(connections, Players.LocalPlayer.CharacterRemoving:Connect(restore))

	if camera and not reduced then
		fovActive = true
		local peak = math.min(original + Settings.FovKick, Settings.FovLimit)
		local inTween =
			TweenService:Create(camera, TweenInfo.new(Settings.FovIn), { FieldOfView = peak })
		local outTween =
			TweenService:Create(camera, TweenInfo.new(Settings.FovOut), { FieldOfView = original })
		zoomIn = inTween
		zoomOut = outTween
		table.insert(
			connections,
			inTween.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and cancelEffect == restore then
					outTween:Play()
				end
			end)
		)
		table.insert(
			connections,
			outTween.Completed:Connect(function()
				if cancelEffect ~= restore then
					return
				end
				camera.FieldOfView = original
				fovActive = false
				if not flash then
					restore()
				end
			end)
		)
		table.insert(
			connections,
			workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(restore)
		)
		inTween:Play()
	end

	local now = os.clock()
	-- No screen flash at all with reduced motion (photosensitive players).
	if not reduced and now - lastFlash >= Settings.FlashInterval then
		lastFlash = now
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "PopImpact"
		local flashSeconds = Settings.FlashSeconds
		effect.Brightness = Settings.FlashBrightness
		effect.Parent = Lighting
		local fadeTween =
			TweenService:Create(effect, TweenInfo.new(flashSeconds), { Brightness = 0 })
		flash = effect
		fade = fadeTween
		table.insert(
			connections,
			fadeTween.Completed:Connect(function()
				clearFlash()
				if not fovActive then
					restore()
				end
			end)
		)
		fadeTween:Play()
	end

	if not fovActive and not flash then
		restore()
	end
end

return table.freeze(PopImpact)
