--!strict
-- Village treats (issue #230): free cosmetic Tools from the shop counters. Christmas only.
-- An invisible prompt anchor sits on each treat spot inside the shops VillageHomes builds on
-- clients. The server lifts each slot with the same shared GroundSnap call, so the anchors match.
-- It checks the player, their distance, a per-player cooldown and that they are not already
-- holding the treat, then clones a Tool and equips it (the shop UI hides the Backpack, so a Tool
-- left there could not be used). A treat already in the Backpack is equipped instead of cloned.
-- No boosts, coins or saves.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local TreatsMath = require(ReplicatedStorage.Shared.TreatsMath)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)
local TreatTools = require(script.Parent.TreatTools)

local Treats = {}

local settings = Config.Season.Treats
type Item = typeof(settings.Items[1])

-- shortcut: cooldowns last for the play session; they are not saved.
local readyAt: { [Player]: { [string]: number } } = {}

local function findTool(parent: Instance?, name: string): Tool?
	local child = parent and parent:FindFirstChild(name)
	return if child and child:IsA("Tool") then child else nil
end

local function onTriggered(
	player: Player,
	item: Item,
	anchor: Part,
	template: Tool,
	reward: RemoteEvent
)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	local backpack = player:FindFirstChildOfClass("Backpack")
	if
		player.Parent ~= Players
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not backpack
	then
		return
	end
	if
		not TreatsMath.inReach(
			root.Position,
			anchor.Position,
			settings.PromptDistance,
			settings.ReachSlack
		)
	then
		return
	end

	local now = workspace:GetServerTimeNow()
	local mine = readyAt[player] or {}
	readyAt[player] = mine
	local packed = findTool(backpack, item.Name)
	local verdict = TreatsMath.decide(
		now,
		mine[item.Id],
		findTool(player.Character, item.Name) ~= nil,
		packed ~= nil
	)
	if verdict == "cooldown" then
		return
	end
	mine[item.Id] = now + settings.CooldownSeconds
	if verdict == "owned" then
		reward:FireClient(
			player,
			anchor.Position,
			settings.AlreadyHaveText,
			settings.AlreadyHaveKind
		)
		return
	end
	humanoid:EquipTool(packed or template:Clone())
end

function Treats.Init()
	if not Config.Season.Christmas then
		return
	end

	-- Same surfaces the client snaps its buildings to: Terrain plus the map's ground part.
	local surfaces: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(surfaces, ground)
	end

	local reward =
		ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(RemoteNames.DropReward) :: RemoteEvent
	local templates = Instance.new("Folder")
	templates.Name = "VillageTreatTools"
	local anchors = Instance.new("Folder")
	anchors.Name = "VillageTreats"
	for _, item in settings.Items do
		TreatTools.build(item).Parent = templates
	end

	for _, slot in VillageHomesLayout.slots() do
		local points = VillageHomesLayout.corners(slot)
		table.insert(points, slot.base.Position)
		-- shortcut: same lift as VillageHomes/VillageSeats; move to a shared helper once both are on main
		local baseY = GroundSnap.fit(GroundSnap.sample(points, surfaces))
		for _, item in settings.Items do
			if item.Shop ~= slot.kind then
				continue
			end
			local anchor = Instance.new("Part")
			anchor.Name = item.Name
			anchor.Size = Vector3.one
			anchor.Position = TreatsMath.anchorPosition(slot.base, baseY, item.Offset)
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanTouch = false
			anchor.CanQuery = false
			anchor.Transparency = 1

			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = item.Name
			prompt.ObjectText = "Free treat"
			prompt.MaxActivationDistance = settings.PromptDistance
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			local template = templates:FindFirstChild(item.Name) :: Tool
			prompt.Triggered:Connect(function(player)
				onTriggered(player, item, anchor, template, reward)
			end)
			anchor.Parent = anchors
		end
	end

	templates.Parent = ServerStorage
	anchors.Parent = workspace
	Players.PlayerRemoving:Connect(function(player)
		readyAt[player] = nil
	end)
end

return table.freeze(Treats)
