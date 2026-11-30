--!strict
-- Feel for the Sky Lap. The server owns the clock. This only shoves your character
-- through the next ring, because you own your own physics.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local BOOST = 86
local LIFT = 24
local SPEED = 36
local SPEED_SECONDS = 1.3
local COOLDOWN = 0.4

local lastBoost = 0
local speedUntil = 0
local savedSpeed: number? = nil

local function rootOf(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function boost(gate: BasePart)
	local now = os.clock()
	if now - lastBoost < COOLDOWN then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = rootOf()
	if not humanoid or humanoid.Health <= 0 or not root then
		return
	end
	if character and character:GetAttribute("Flopping") == true then
		return
	end
	lastBoost = now
	local forward = gate.CFrame.LookVector
	root.AssemblyLinearVelocity = forward * BOOST + Vector3.new(0, LIFT, 0)
	if not savedSpeed then
		savedSpeed = humanoid.WalkSpeed
	end
	humanoid.WalkSpeed = SPEED
	speedUntil = now + SPEED_SECONDS
end

local function watch(gate: Instance)
	if not gate:IsA("BasePart") then
		return
	end
	gate.Touched:Connect(function(hit)
		local character = player.Character
		if character and hit:IsDescendantOf(character) then
			boost(gate)
		end
	end)
end

for _, gate in CollectionService:GetTagged("SkyGate") do
	watch(gate)
end
CollectionService:GetInstanceAddedSignal("SkyGate"):Connect(watch)

task.spawn(function()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	while true do
		task.wait(0.2)
		local character = player.Character
		humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and savedSpeed and os.clock() >= speedUntil then
			humanoid.WalkSpeed = savedSpeed
			savedSpeed = nil
		end
		local cheer = player:GetAttribute("SkyLapCheer")
		if typeof(cheer) == "number" and workspace:GetServerTimeNow() - cheer < 0.4 then
			local root = rootOf()
			if root then
				root.AssemblyAngularVelocity = Vector3.yAxis * 8
			end
		end
	end
end)
