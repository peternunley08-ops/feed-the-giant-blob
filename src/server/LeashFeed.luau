--!strict
-- Walk-Fed Leash Blobs (issue #245). While a player has a Blob Baby equipped, the SERVER samples
-- their HumanoidRootPart and turns walking into charge (LeashFeedMath). Arriving at their OWN
-- blob with a full charge pays one feeding burst through Blobs.AddMass, capped by a cooldown and
-- a per-minute limit. No remote: the client only reads the LeashCharge / LeashDeliveryId attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LeashFeedMath = require(ReplicatedStorage.Shared.LeashFeedMath)
local Babies = require(script.Parent.Babies)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)
local SafeTick = require(script.Parent.SafeTick)

local settings = Config.LeashFeed

type State = {
	character: Model?,
	last: Vector3?,
	charge: number,
	deliveries: { number },
}

local LeashFeed = {}
local states: { [Player]: State } = {}

local function livingRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then root else nil
end

-- Pays the burst when the player stands at their own full-charged blob. Returns true if it paid.
local function tryDeliver(player: Player, state: State, position: Vector3, now: number): boolean
	if state.charge < settings.WalkChargeMax then
		return false
	end
	local data = PlayerData.Get(player)
	local food = data and Config.Foods[data.FoodLevel]
	local plot = Blobs.PlotOf(player) -- nil while rebirthing or without a blob
	if not food or not plot then
		return false
	end
	if (position - plot.blobCenter).Magnitude - plot.blobRadius > settings.DeliveryRange then
		return false
	end
	local recent = LeashFeedMath.Recent(state.deliveries, now)
	state.deliveries = recent
	if not LeashFeedMath.CanDeliver(recent, now, settings) then
		return false
	end
	Blobs.AddMass(player, food.Mass * settings.DeliveryMassMultiplier)
	state.deliveries = LeashFeedMath.Record(recent, now)
	state.charge = 0
	Babies.OnDelivery(player)
	player:SetAttribute("LeashDeliveryId", (player:GetAttribute("LeashDeliveryId") or 0) + 1)
	return true
end

local function sample(player: Player, dt: number, now: number)
	local data = PlayerData.Get(player)
	local state = states[player]
	if not data or #data.EquippedBabies == 0 then
		-- No baby on the leash: nothing charges, and the meter resets.
		if state then
			state.charge = 0
			state.last = nil
			player:SetAttribute("LeashCharge", 0)
		end
		return
	end

	local root = livingRoot(player)
	if not state then
		state = { charge = 0, deliveries = {} }
		states[player] = state
	end
	if not root then
		state.last = nil
		return
	end

	-- A new character is a respawn: start measuring from where it stands.
	if state.character ~= root.Parent then
		state.character = root.Parent :: Model?
		state.last = nil
	end
	local position = root.Position
	state.charge =
		LeashFeedMath.Advance(state.charge, state.last or position, position, dt, settings)
	state.last = position
	tryDeliver(player, state, position, now)

	-- Two decimals keeps the attribute from replicating on every tiny change.
	player:SetAttribute(
		"LeashCharge",
		math.floor(state.charge / settings.WalkChargeMax * 100 + 0.5) / 100
	)
end

function LeashFeed.Init()
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	task.spawn(function()
		local lastTick = os.clock()
		while true do
			task.wait(settings.SampleSeconds)
			local now = os.clock()
			local dt = now - lastTick
			lastTick = now
			SafeTick.Run("LeashFeed", function()
				for _, player in Players:GetPlayers() do
					sample(player, dt, now)
				end
			end)
		end
	end)
end

return table.freeze(LeashFeed)
