--!strict
-- Squish Park, client side (M24). Each player owns their character's physics, so the two
-- things that move your own avatar happen here:
--   * Bounce pads and the wobble ball: standing on a BouncePad launches you up by its
--     BouncePower attribute. The MegaPad (205) goes about 100 studs up, high enough to see all 8 plots.
--   * Flop: when the server marks your character Flopping (the Flop button swapped its
--     joints for ball sockets), the humanoid goes into the Physics state so it falls over,
--     then gets back up when the 2 seconds are over.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FlopController = {}

local player = Players.LocalPlayer
local BOUNCE_COOLDOWN = 0.45

local lastBounce = 0
local pads: { BasePart } = {}

local function rebuildPads()
	table.clear(pads)
	for _, pad in CollectionService:GetTagged("BouncePad") do
		if pad:IsA("BasePart") then
			table.insert(pads, pad)
		end
	end
end

-- True when the root is over a pad or against the wobble ball, not high above it.
-- shortcut: a flat radius plus 1.5 studs, not a real overlap. Upgrade if a pad is not a disc or a ball.
local function standingOn(root: BasePart, pad: BasePart): boolean
	local offset = root.Position - pad.Position
	local radius = math.max(pad.Size.X, pad.Size.Y, pad.Size.Z) / 2
	local flat = Vector2.new(offset.X, offset.Z).Magnitude
	return flat <= radius + 1.5 and offset.Y > -radius and offset.Y < radius + 6
end

local function launch(pad: BasePart)
	local character = player.Character
	if not character or character:GetAttribute("Flopping") == true then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local power = pad:GetAttribute("BouncePower")
	if
		not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or typeof(power) ~= "number"
		or power <= 0
	then
		return
	end
	-- If the ball and a pad overlap, take the stronger launch.
	for _, other in pads do
		if other:IsA("BasePart") and other ~= pad and standingOn(root, other) then
			local otherPower = other:GetAttribute("BouncePower")
			if typeof(otherPower) == "number" and otherPower > power then
				power = otherPower
			end
		end
	end
	local now = os.clock()
	if now - lastBounce < BOUNCE_COOLDOWN then
		return
	end
	lastBounce = now
	-- The floor cancels an upward shove while you are still standing on the pad.
	root.CFrame += Vector3.yAxis * 2
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, power, velocity.Z)
end

local function watchPad(pad: Instance)
	if pad:IsA("BasePart") then
		pad.Touched:Connect(function(hit)
			local character = player.Character
			if character and hit:IsDescendantOf(character) then
				launch(pad)
			end
		end)
	end
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local savedCollide: { [BasePart]: boolean } = {}
	character:GetAttributeChangedSignal("Flopping"):Connect(function()
		if character:GetAttribute("Flopping") == true then
			-- Limbs need collision while floppy, or they sink through the floor.
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					savedCollide[part] = part.CanCollide
					part.CanCollide = true
				end
			end
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				-- A small backwards shove so the flop always reads as a flop.
				root.AssemblyLinearVelocity += root.CFrame.LookVector * -12 + Vector3.yAxis * 8
			end
		else
			for part, collide in savedCollide do
				if part.Parent then
					part.CanCollide = collide
				end
			end
			table.clear(savedCollide)
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

function FlopController.Init()
	rebuildPads()
	for _, pad in pads do
		watchPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("BouncePad"):Connect(function(pad)
		watchPad(pad)
		rebuildPads()
	end)
	CollectionService:GetInstanceRemovedSignal("BouncePad"):Connect(rebuildPads)
	-- Touched often never fires when you walk onto a pad, so check the pads directly.
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local best: BasePart? = nil
		local bestPower = 0
		for _, pad in pads do
			if pad:IsA("BasePart") and standingOn(root, pad) then
				local power = pad:GetAttribute("BouncePower")
				if typeof(power) == "number" and power > bestPower then
					best = pad
					bestPower = power
				end
			end
		end
		if best then
			launch(best)
		end
	end)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return table.freeze(FlopController)
