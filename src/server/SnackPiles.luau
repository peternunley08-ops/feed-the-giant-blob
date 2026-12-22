--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SnackPileMath = require(ReplicatedStorage.Shared.SnackPileMath)
local Blobs = require(script.Parent.Blobs)
local PlayerData = require(script.Parent.PlayerData)
local RemoteGuard = require(script.Parent.RemoteGuard)
local SafeTick = require(script.Parent.SafeTick)

local cfg = Config.SnackPiles
type Area = typeof(cfg.Areas.BlobPlaza)
type Pile = { part: Part, prompt: ProximityPrompt, area: Area, hp: number, owner: Player? }
local piles: { [string]: Pile } = {}
local targets: { [Player]: Pile } = {}
local SnackPiles = {}

local function makePile(parent: Folder, id: string, area: Area, position: Vector3): Pile
	local base: Part? = nil
	for i = 1, 3 do
		local part = Instance.new("Part")
		local width = 6 - i
		local y = position.Y + (i - 0.5) * cfg.LayerHeight
		part.Shape = area.Shape
		part.Size = Vector3.new(width, cfg.LayerHeight, width)
		part.CFrame = CFrame.new(position.X, y, position.Z)
		if area.Shape == Enum.PartType.Cylinder then
			part.Size = Vector3.new(cfg.LayerHeight, width, width)
			part.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		end
		part.Color = area.Color:Lerp(Color3.new(1, 1, 1), (i - 1) * 0.18)
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		if base then
			part.Parent = base
		else
			base = part
		end
	end
	assert(base, "Snack pile has a base")
	base.Name = id
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SnackPilePrompt"
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = cfg.Reach
	prompt.ClickablePrompt = true
	prompt.ActionText = "Send babies"
	prompt.Parent = base
	base.Parent = parent
	return { part = base, prompt = prompt, area = area, hp = area.HP }
end

local function updatePrompt(pile: Pile)
	local area = pile.area
	local powerText = if area.Power > 0 then (" · %d Power"):format(area.Power) else ""
	pile.part:SetAttribute("Health", pile.hp / area.HP) -- the client shrinks and shakes the pile
	pile.prompt.ObjectText = ("%s · %d HP%s"):format(area.Name, math.ceil(pile.hp), powerText)
end

local function distance(player: Player, pile: Pile): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	return if root and humanoid.Health > 0
		then (root.Position - pile.part.Position).Magnitude
		else math.huge
end

local function powerOf(player: Player): number
	local power = player:GetAttribute("BabyTeamPower")
	return if typeof(power) == "number" then power else 0
end

local function stop(player: Player, pile: Pile)
	targets[player] = nil
	pile.owner = nil
	pile.hp = pile.area.HP
	updatePrompt(pile)
	player:SetAttribute("SnackPileTarget", nil)
end

function SnackPiles.Init()
	local folder = Instance.new("Folder")
	folder.Name = "SnackPiles"
	for _, region in Config.MapRegions.List do
		local area = (cfg.Areas :: { [string]: Area })[region.Id]
		for index, position in area.Spots do
			local id = region.Id .. index
			local pile = makePile(folder, id, area, position)
			piles[id] = pile
			updatePrompt(pile)
		end
	end
	folder.Parent = workspace

	local remotes = ReplicatedStorage.Remotes
	local notice = remotes[RemoteNames.DropReward] :: RemoteEvent
	local reward = remotes[RemoteNames.SnackPileReward] :: RemoteEvent
	RemoteGuard.On(RemoteNames.TargetSnackPile, 2, function(id, ...)
		return select("#", ...) == 0 and typeof(id) == "string" and #id <= 32
	end, function(player, id: string)
		local pile = piles[id]
		if
			not pile
			or pile.part.Parent ~= folder
			or not PlayerData.Get(player)
			or not Blobs.PlotOf(player)
		then
			return
		end
		local range = distance(player, pile)
		if range > cfg.Reach or pile.owner == player then
			return
		end
		local power = powerOf(player)
		if not SnackPileMath.CanAttack(power, pile.area.Power, range, cfg.Reach) then
			local text = if power == 0
				then "Equip a baby first!"
				else ("Need %d team Power"):format(pile.area.Power)
			notice:FireClient(player, pile.part.Position, text, "Notice")
			return
		end
		if pile.owner then
			notice:FireClient(player, pile.part.Position, "This pile is busy", "Notice")
			return
		end
		local old = targets[player]
		if old then
			stop(player, old)
		end
		targets[player] = pile
		pile.owner = player
		player:SetAttribute("SnackPileTarget", pile.part.Position)
	end)

	Players.PlayerRemoving:Connect(function(player)
		local pile = targets[player]
		if pile then
			stop(player, pile)
		end
	end)

	task.spawn(function()
		while true do
			local elapsed = math.min(task.wait(cfg.Tick), cfg.Tick * 2)
			SafeTick.Run("SnackPiles", function()
				for player, pile in targets do
					local data = PlayerData.Get(player)
					local power = powerOf(player)
					if
						not data
						or not Blobs.PlotOf(player)
						or not SnackPileMath.CanAttack(
							power,
							pile.area.Power,
							distance(player, pile),
							cfg.Reach
						)
					then
						stop(player, pile)
						continue
					end
					local hp = SnackPileMath.Damage(pile.hp, power, elapsed)
					if hp > 0 then
						pile.hp = hp
						updatePrompt(pile)
						continue
					end
					pile.part.Parent = nil
					stop(player, pile)
					task.delay(cfg.Respawn, function()
						pile.part.Parent = folder
					end)
					local area = pile.area
					local paid = PlayerData.AddCash(player, area.Coins)
					Blobs.AddMass(player, BlobMath.PopMass(data.Tier, data.BigBangs) * area.Food)
					reward:FireClient(
						player,
						pile.part.Position,
						Config.Foods[data.FoodLevel].Id,
						if paid then area.Coins else 0
					)
				end
			end)
		end
	end)
end

return table.freeze(SnackPiles)
