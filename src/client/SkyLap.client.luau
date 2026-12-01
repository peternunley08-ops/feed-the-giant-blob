--!strict
-- The server flies the character through the rings and owns the clock.
-- This only plays the short spin when a new best time lands.

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local function rootOf(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local cheer = player:GetAttribute("SkyLapCheer")
		if typeof(cheer) == "number" and workspace:GetServerTimeNow() - cheer < 0.4 then
			local root = rootOf()
			if root then
				root.AssemblyAngularVelocity = Vector3.yAxis * 8
			end
		end
	end
end)
