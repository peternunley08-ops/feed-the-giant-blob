--!strict
-- Squish Park (M24): a just-for-fun physics playground off the plaza. Nothing here pays coins.
--   * The Wobble Ball is pushable but always stays inside the park.
--   * The Flop button ragdolls your avatar for 2 seconds, then you get back up.
-- Bounce pads run on the client (FlopController), because each player owns their
-- character's physics and a server-set velocity would be overwritten.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SquishPark = {}

local FLOP_SECONDS = 2
local BALL_DENSITY = 0.3
local RESET_DROP = -30

local flopping: { [Model]: boolean } = {}

-- Swaps every Motor6D for a BallSocketConstraint so the avatar goes floppy, then swaps back.
local function flop(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or flopping[character] then
		return
	end
	flopping[character] = true

	local swapped: { { motor: Motor6D, socket: BallSocketConstraint, a0: Attachment, a1: Attachment } } =
		{}
	for _, motor in character:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			local a0 = Instance.new("Attachment")
			a0.Name = "FlopA0"
			a0.CFrame = motor.C0
			a0.Parent = motor.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "FlopA1"
			a1.CFrame = motor.C1
			a1.Parent = motor.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "FlopSocket"
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = 60
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -45
			socket.TwistUpperAngle = 45
			socket.Parent = motor.Parent
			motor.Enabled = false
			table.insert(swapped, { motor = motor, socket = socket, a0 = a0, a1 = a1 })
		end
	end
	-- The client sees this and puts its humanoid into the Physics state (see FlopController).
	character:SetAttribute("Flopping", true)

	task.delay(FLOP_SECONDS, function()
		for _, joint in swapped do
			if joint.motor.Parent then
				joint.motor.Enabled = true
			end
			joint.socket:Destroy()
			joint.a0:Destroy()
			joint.a1:Destroy()
		end
		if character.Parent then
			character:SetAttribute("Flopping", false)
		end
		flopping[character] = nil
	end)
end

local function setupBall(ball: BasePart, floor: BasePart)
	local home = ball.CFrame
	local center = floor.Position
	-- The floor is an upright cylinder; its Y size is the diameter.
	local limit = floor.Size.Y / 2 - ball.Size.X / 2
	ball.CustomPhysicalProperties = PhysicalProperties.new(BALL_DENSITY, 0.3, 0.85, 1, 1)
	-- The server simulates the ball so it can always keep it in the park.
	ball:SetNetworkOwner(nil)

	RunService.Heartbeat:Connect(function()
		if not ball.Parent then
			return
		end
		local offset = (ball.Position - center) * Vector3.new(1, 0, 1)
		if ball.Position.Y < RESET_DROP or offset.Magnitude > limit + 12 then
			ball.AssemblyLinearVelocity = Vector3.zero
			ball.AssemblyAngularVelocity = Vector3.zero
			ball.CFrame = home
		elseif offset.Magnitude > limit then
			-- Nudge it back onto the floor and send it rolling inward.
			local inward = -offset.Unit
			ball.CFrame = CFrame.new(
				center + offset.Unit * limit + Vector3.yAxis * (ball.Position.Y - center.Y)
			)
			local velocity = ball.AssemblyLinearVelocity
			ball.AssemblyLinearVelocity = Vector3.new(inward.X * 25, velocity.Y, inward.Z * 25)
		end
	end)
end

function SquishPark.Init()
	local map = workspace:FindFirstChild("Map")
	local park = map and map:FindFirstChild("SquishPark")
	if not park then
		warn("SquishPark: Workspace.Map.SquishPark is missing.")
		return
	end
	local floor = park:FindFirstChild("Floor")
	local ball = park:FindFirstChild("WobbleBall")
	if floor and floor:IsA("BasePart") and ball and ball:IsA("BasePart") then
		setupBall(ball, floor)
	end
	local button = park:FindFirstChild("FlopButton")
	local prompt = button and button:FindFirstChild("FlopPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(flop)
	end
	Players.PlayerRemoving:Connect(function(player)
		if player.Character then
			flopping[player.Character] = nil
		end
	end)
end

return table.freeze(SquishPark)
