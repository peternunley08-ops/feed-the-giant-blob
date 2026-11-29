--!strict
-- Squish Park, client side (M24). Each player owns their character's physics, so the two
-- things that move your own avatar happen here:
--   * Bounce pads: touching a BouncePad launches you up by its BouncePower attribute.
--     The MegaPad (205) goes about 100 studs up, high enough to see all 8 plots.
--   * Flop: when the server marks your character Flopping (the Flop button swapped its
--     joints for ball sockets), the humanoid goes into the Physics state so it falls over,
--     then gets back up when the 2 seconds are over.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local FlopController = {}

local player = Players.LocalPlayer
local BOUNCE_COOLDOWN = 0.4

local lastBounce = 0

local function onPadTouched(pad: BasePart, hit: BasePart)
	local character = player.Character
	if
		not character
		or not hit:IsDescendantOf(character)
		or character:GetAttribute("Flopping") == true
	then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local power = pad:GetAttribute("BouncePower")
	if not root or not root:IsA("BasePart") or not humanoid or typeof(power) ~= "number" then
		return
	end
	local now = os.clock()
	if now - lastBounce < BOUNCE_COOLDOWN then
		return
	end
	lastBounce = now
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, power, velocity.Z)
end

local function watchPad(pad: Instance)
	if pad:IsA("BasePart") then
		pad.Touched:Connect(function(hit)
			onPadTouched(pad, hit)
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
	for _, pad in CollectionService:GetTagged("BouncePad") do
		watchPad(pad)
	end
	CollectionService:GetInstanceAddedSignal("BouncePad"):Connect(watchPad)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return table.freeze(FlopController)
