--!strict
--[[
Drops: Surprise drops that fall on your plot while the bar fills (issue #78).

The server owns everything that matters: when a drop falls, where it lands, what it holds
and who may grab it. Each drop is an invisible, anchored hitbox tagged "SurpriseDrop" on the
owner's plot; clients draw the parachute, bounce, bob and sparkle around it (DropsFx).

Grabbing: walk into it (Touched, plus a 0.25 s poll, then a distance check against the character's root) or tap
it (the GrabDrop remote, rate-limited by RemoteGuard, with its own distance check). The plot
owner can grab, and so can a friend standing on the owner's plot; then both get the reward.

Drops land on the pad while it has room. Once the blob covers it (tiers 3-6 late in the
fill) they land on the front apron instead: the grass just off the pad toward PlotSpawn,
where players stand to feed a big blob. "On the plot" therefore means within PlotZoneRadius
of the BlobAnchor, not just over the 40x40 pad.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Bonuses = require(ReplicatedStorage.Shared.Bonuses)
local Config = require(ReplicatedStorage.Shared.Config)
local DropMath = require(ReplicatedStorage.Shared.DropMath)
local MegaPopMath = require(ReplicatedStorage.Shared.MegaPopMath)
local PurchaseConfig = require(ReplicatedStorage.Shared.PurchaseConfig)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local SafeTick = require(script.Parent.SafeTick)
local Blobs = require(script.Parent.Blobs)
local BonusSources = require(script.Parent.BonusSources)
local DailyJobs = require(script.Parent.DailyJobs)
local Friends = require(script.Parent.Friends)
local PlayerData = require(script.Parent.PlayerData)
local Purchases = require(script.Parent.Purchases)
local RemoteGuard = require(script.Parent.RemoteGuard)

type Drop = {
	id: number,
	owner: Player,
	pad: BasePart,
	hitbox: Part?,
	position: Vector3,
	kind: string,
	-- What a Gift Box holds ("SnackPile" or "CoinBag"); rolled when it spawns.
	inner: string?,
	landsAt: number,
	expiresAt: number,
	grabbed: boolean,
}

local TAG = "SurpriseDrop"
local NO_WEIGHTS = "all drop weights are zero"
local NO_SPOT = "no free landing spot"
local settings = Config.SurpriseDrops
local Drops = {}
local random = Random.new()
local drops: { [number]: Drop } = {}
local dueAt: { [Player]: number } = {}
type StudioWait = { since: number, reason: string, warned: boolean }
local studioWaits: { [Player]: StudioWait } = {}
local isStudio = RunService:IsStudio()
local lastId = 0
local initialized = false

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local dropGrabbed = remotes:WaitForChild(RemoteNames.DropGrabbed) :: RemoteEvent
local dropReward = remotes:WaitForChild(RemoteNames.DropReward) :: RemoteEvent

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function nextDelay(): number
	return random:NextNumber(settings.MinSeconds, settings.MaxSeconds)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then root else nil
end

local function padOf(plot: Model): BasePart?
	local pad = plot:FindFirstChild("Pad")
	return if pad and pad:IsA("BasePart") then pad else nil
end

-- True when `position` is on the plot (pad or apron: within PlotZoneRadius of the anchor in
-- X/Z, which stays closer to this plot than any neighbor) and not far above it.
local function isOnPlot(anchor: BasePart, pad: BasePart, position: Vector3): boolean
	local offset = position - anchor.Position
	if Vector2.new(offset.X, offset.Z).Magnitude > settings.PlotZoneRadius then
		return false
	end
	local localY = pad.CFrame:PointToObjectSpace(position).Y
	local halfY = pad.Size.Y / 2
	return localY >= -halfY - settings.HitboxSize and localY <= halfY + settings.StandHeight
end

local function countFor(owner: Player): number
	local count = 0
	for _, drop in drops do
		if drop.owner == owner then
			count += 1
		end
	end
	return count
end

local function blocker(pad: BasePart, position: Vector3, radius: number): DropMath.Blocker
	local localPoint = pad.CFrame:PointToObjectSpace(position)
	return { x = localPoint.X, z = localPoint.Z, radius = radius }
end

-- Half-diagonal of a part in X/Z: a circle that covers its corners whatever the clearance.
local function footprint(part: BasePart): number
	return Vector2.new(part.Size.X, part.Size.Z).Magnitude * 0.5
end

-- How close a drop's center may come to the blob's center before the blob covers it.
local function blobReach(info: Blobs.PlotInfo): number
	return info.blobRadius + DropMath.DropExtent
end

-- The free ring around the blob that landing spots are sampled from.
local function ringFor(info: Blobs.PlotInfo, pad: BasePart): DropMath.Ring
	local center = pad.CFrame:PointToObjectSpace(info.blobCenter)
	return { x = center.X, z = center.Z, inner = DropMath.RingInner(info.blobRadius) }
end

-- The front apron toward PlotSpawn (pad-local), matching Nibblet's outward direction.
local function apronFor(info: Blobs.PlotInfo, pad: BasePart): DropMath.Apron
	local anchor = pad.CFrame:PointToObjectSpace(info.anchor.Position)
	local spawn = pad.CFrame:PointToObjectSpace(info.spawn.Position)
	local toward = Vector3.new(spawn.X - anchor.X, 0, spawn.Z - anchor.Z)
	local outward = if toward.Magnitude > 0 then toward.Unit else Vector3.xAxis
	local keepOff = settings.ApronPadClearance + settings.HitboxSize / 2
	return {
		x = anchor.X,
		z = anchor.Z,
		inner = DropMath.RingInner(info.blobRadius),
		outer = settings.ApronOuter,
		dirX = outward.X,
		dirZ = outward.Z,
		halfAngle = math.rad(settings.ApronHalfAngle),
		padHalfX = pad.Size.X / 2 + keepOff,
		padHalfZ = pad.Size.Z / 2 + keepOff,
		spawnX = spawn.X,
		spawnZ = spawn.Z,
		reach = settings.ApronSpawnReach,
	}
end

-- The POP pad, the spawn pad and the owner's other drops. A pad only needs its own
-- half-diagonal plus the drop's reach (and a small PadClearance) to stay clear.
local function blockersFor(owner: Player, info: Blobs.PlotInfo, pad: BasePart): { DropMath.Blocker }
	local list = {
		blocker(
			pad,
			info.button.Position,
			footprint(info.button) + DropMath.DropExtent + settings.PadClearance
		),
		blocker(
			pad,
			info.spawn.Position,
			footprint(info.spawn) + DropMath.DropExtent + settings.PadClearance
		),
	}
	for _, drop in drops do
		if drop.owner == owner then
			table.insert(list, blocker(pad, drop.position, settings.DropSpacing))
		end
	end
	return list
end

local function removeDrop(drop: Drop)
	if drops[drop.id] == drop then
		drops[drop.id] = nil
	end
	if drop.hitbox then
		drop.hitbox:Destroy()
	end
end

-- True when the owner's blob has grown over the drop (X/Z distance, drop extent included).
local function isUnderBlob(drop: Drop, info: Blobs.PlotInfo): boolean
	local offset = drop.position - info.blobCenter
	return Vector2.new(offset.X, offset.Z).Magnitude < blobReach(info)
end

-- The shared claim gate: live, landed, not expired, on a live plot and not under the blob.
local function isClaimable(drop: Drop, now: number): boolean
	if drop.grabbed or drops[drop.id] ~= drop or now < drop.landsAt or now >= drop.expiresAt then
		return false
	end
	local hitbox = drop.hitbox
	local info = Blobs.PlotOf(drop.owner)
	return hitbox ~= nil
		and info ~= nil
		and hitbox.Parent == info.model
		and drop.owner.Parent == Players
		and not isUnderBlob(drop, info)
end

-- The friend must be standing on the owner's plot (pad or apron); the owner just needs to be
-- in range.
local function mayGrab(player: Player, drop: Drop): boolean
	if player == drop.owner then
		return true
	end
	local root = rootOf(player)
	local info = Blobs.PlotOf(drop.owner)
	return root ~= nil
		and info ~= nil
		and drop.owner.Parent == Players
		and Friends.AreFriends(drop.owner, player)
		and isOnPlot(info.anchor, drop.pad, root.Position)
end

local function coinReward(recipient: Player, multiplier: number): number?
	local data = PlayerData.Get(recipient)
	if not data then
		return nil
	end
	local food = Config.Foods[math.clamp(math.floor(data.FoodLevel), 1, #Config.Foods)]
	local cooldown =
		Config.ArmCooldowns[math.clamp(math.floor(data.ArmLevel), 1, #Config.ArmCooldowns)]
	if not food or not cooldown then
		return nil
	end
	local coinsPerThrow = math.floor(food.Coins * BlobMath.CoinMultiplier(data.Tier))
	local base = DropMath.CoinBase(coinsPerThrow, cooldown, multiplier)
	-- OwnsPass can yield, so check the player and their data again afterwards.
	local doublePass = PurchaseConfig.Passes.DoubleCoins
	local doubleCoins = doublePass ~= 0 and Purchases.OwnsPass(recipient, doublePass)
	if recipient.Parent ~= Players or PlayerData.Get(recipient) ~= data then
		return nil
	end
	local coins = Bonuses.ApplyCoins(base, 1, BonusSources.DropCoins(data, doubleCoins))
	return if PlayerData.AddCash(recipient, coins) then coins else nil
end

local function snackReward(recipient: Player, multiplier: number): number?
	local data = PlayerData.Get(recipient)
	if not data then
		return nil
	end
	local popMass = BlobMath.PopMass(data.Tier, data.BigBangs)
	Blobs.AddMass(recipient, DropMath.SnackMass(popMass, multiplier))
	return math.round(settings.SnackMassShare * multiplier * 100)
end

-- Gives one player the drop's reward and tells their client what they got.
local function giveReward(recipient: Player, drop: Drop)
	local isGift = drop.kind == "GiftBox"
	local kind = if isGift then drop.inner or "SnackPile" else drop.kind
	local multiplier = if isGift then settings.GiftMultiplier else 1
	local text: string? = nil
	if kind == "CoinBag" then
		local coins = coinReward(recipient, multiplier)
		text = if coins then "+" .. MegaPopMath.Commas(coins) .. " coins" else nil
	elseif kind == "SnackPile" then
		local percent = snackReward(recipient, multiplier)
		text = if percent then "+" .. percent .. "% fuller!" else nil
	elseif kind == "GoldenSnack" then
		BonusSources.GrantYum(recipient, settings.YumSeconds)
		text = string.format(
			"%s +%d%% growth for %ds",
			settings.YumName,
			math.round((settings.YumGrowthMultiplier - 1) * 100),
			settings.YumSeconds
		)
	end
	if text and recipient.Parent == Players then
		dropReward:FireClient(recipient, drop.position, text, kind, isGift)
	end
end

local function grab(player: Player, drop: Drop?, range: number)
	if not drop or not isClaimable(drop, serverNow()) then
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - drop.position).Magnitude > range then
		return
	end
	if not mayGrab(player, drop) then
		return
	end
	-- One grab per drop: mark it before any reward code can yield.
	drop.grabbed = true
	removeDrop(drop)
	dropGrabbed:FireAllClients(drop.id, drop.position, drop.kind, drop.inner or "")
	task.spawn(giveReward, player, drop)
	DailyJobs.OnEvent(player, "Drop")
	if player ~= drop.owner and drop.owner.Parent == Players then
		task.spawn(giveReward, drop.owner, drop)
	end
end

local function makeHitbox(drop: Drop, plot: Model): Part
	local hitbox = Instance.new("Part")
	hitbox.Name = "SurpriseDrop"
	hitbox.Size = Vector3.one * settings.HitboxSize
	hitbox.CFrame = CFrame.new(drop.position)
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanQuery = false
	hitbox.CanTouch = true
	hitbox.CastShadow = false
	hitbox:SetAttribute("DropId", drop.id)
	hitbox:SetAttribute("Kind", drop.kind)
	hitbox:SetAttribute("OwnerUserId", drop.owner.UserId)
	hitbox:SetAttribute("LandsAt", drop.landsAt)
	hitbox:SetAttribute("ExpiresAt", drop.expiresAt)
	hitbox.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player then
			grab(player, drops[drop.id], settings.TouchRange)
		end
	end)
	CollectionService:AddTag(hitbox, TAG)
	hitbox.Parent = plot
	return hitbox
end

local function nextNumber(): number
	return random:NextNumber()
end

-- Where a new drop lands, in world space: on the pad while it has room, else on the front
-- apron (on the ground, not floating at pad height). Nil when neither has a free spot.
local function landingSpot(owner: Player, info: Blobs.PlotInfo, pad: BasePart): Vector3?
	local blockers = blockersFor(owner, info, pad)
	local ring = ringFor(info, pad)
	local x, z = DropMath.PickSpot(
		nextNumber,
		pad.Size.X / 2,
		pad.Size.Z / 2,
		settings.EdgeMargin,
		ring,
		blockers
	)
	if x and z then
		return pad.CFrame:PointToWorldSpace(
			Vector3.new(x, pad.Size.Y / 2 + settings.HitboxSize / 2, z)
		)
	end
	-- Off the pad the blob itself is a blocker too (the apron is measured from the anchor).
	local apronBlockers = table.clone(blockers)
	table.insert(apronBlockers, { x = ring.x, z = ring.z, radius = ring.inner })
	x, z = DropMath.PickApronSpot(nextNumber, apronFor(info, pad), apronBlockers)
	if not x or not z then
		return nil
	end
	local world = pad.CFrame:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(world.X, settings.GroundY + settings.HitboxSize / 2, world.Z)
end

-- Drops one on the owner's plot. Returns a reason when the attempt has to be skipped.
local function spawnDrop(owner: Player, info: Blobs.PlotInfo, pad: BasePart): string?
	if DropMath.TotalWeight() <= 0 then
		return NO_WEIGHTS
	end
	local position = landingSpot(owner, info, pad)
	if not position then
		return NO_SPOT
	end
	local kind = DropMath.KindForRoll(random:NextNumber())
	local now = serverNow()
	lastId += 1
	local drop: Drop = {
		id = lastId,
		owner = owner,
		pad = pad,
		hitbox = nil,
		position = position,
		kind = kind,
		inner = if kind == "GiftBox" then DropMath.GiftForRoll(random:NextNumber()) else nil,
		landsAt = now + settings.FallSeconds,
		expiresAt = now + settings.FallSeconds + settings.LifetimeSeconds,
		grabbed = false,
	}
	drops[drop.id] = drop
	drop.hitbox = makeHitbox(drop, info.model)
	return nil
end

-- Works out whether `owner` gets a drop now. Drops wait for the tutorial's first POP, a
-- blob that is not full and the owner standing on their own plot (pad or apron).
local function tick(owner: Player, now: number): string?
	local data = PlayerData.Get(owner)
	local info = Blobs.PlotOf(owner)
	local pad = if info then padOf(info.model) else nil
	if not data or not info or not pad then
		dueAt[owner] = nil
		return if not data
			then "player data missing"
			elseif not info then "plot missing"
			else "pad missing"
	end
	if data.Pops < 1 then
		return "first POP required"
	end
	if data.Mass >= BlobMath.PopMass(data.Tier, data.BigBangs) then
		return "blob full"
	end
	local root = rootOf(owner)
	if not root then
		return "no living character"
	end
	if not isOnPlot(info.anchor, pad, root.Position) then
		return "owner outside plot"
	end
	local due = dueAt[owner]
	if not due then
		dueAt[owner] = now + nextDelay()
		return nil
	end
	if now < due then
		-- Keep a failed attempt visible through the delay before the next try.
		local wait = studioWaits[owner]
		local reason = if wait then wait.reason else nil
		return if reason == NO_SPOT or reason == NO_WEIGHTS then reason else nil
	end
	if countFor(owner) >= settings.MaxPerPlot then
		return "plot at drop limit"
	end
	local failure = spawnDrop(owner, info, pad)
	dueAt[owner] = now + nextDelay()
	return failure
end

local function warnIfWaiting(owner: Player, now: number, reason: string?)
	local wait = studioWaits[owner]
	if wait and wait.warned then
		return
	end
	if not reason then
		studioWaits[owner] = nil
		return
	end
	if not wait or wait.reason ~= reason then
		studioWaits[owner] = { since = now, reason = reason, warned = false }
	elseif now - wait.since >= settings.StudioWarningSeconds then
		wait.warned = true
		warn(("Drops: waiting — %s (%s)"):format(reason, owner.Name))
	end
end

-- Removes drops that expired, lost their plot or hitbox, or that the growing blob now covers
-- (the blob keeps growing after a drop lands, so the spawn-time check is not enough).
local function sweep(now: number)
	for _, drop in drops do
		local hitbox = drop.hitbox
		local info = Blobs.PlotOf(drop.owner)
		if
			now >= drop.expiresAt
			or drop.owner.Parent ~= Players
			or not hitbox
			or not hitbox.Parent
			or not info
			or isUnderBlob(drop, info)
		then
			removeDrop(drop)
		end
	end
end

-- Touched only fires on movement, so a drop that lands on you, or that you stand next to,
-- would never be collected. Poll walk-in range too (grab re-checks everything).
local function touchSweep()
	for _, player in Players:GetPlayers() do
		for _, drop in drops do
			grab(player, drop, settings.TouchRange)
		end
	end
end

-- Studio only: drop one on `player`'s plot right away (skips the timer and the checks).
function Drops.StudioDropNow(player: Player): boolean
	local info = Blobs.PlotOf(player)
	local pad = if info then padOf(info.model) else nil
	if not RunService:IsStudio() or not info or not pad then
		return false
	end
	return spawnDrop(player, info, pad) == nil
end

function Drops.Init()
	if initialized then
		return
	end
	initialized = true

	RemoteGuard.On(RemoteNames.GrabDrop, settings.GrabRatePerSecond, function(...)
		local id = ...
		return select("#", ...) == 1
			and typeof(id) == "number"
			and id == id
			and id % 1 == 0
			and id > 0
	end, function(player: Player, id: number)
		grab(player, drops[id], settings.TapRange)
	end)

	Players.PlayerRemoving:Connect(function(player)
		dueAt[player] = nil
		studioWaits[player] = nil
		for _, drop in drops do
			if drop.owner == player then
				removeDrop(drop)
			end
		end
	end)

	task.spawn(function()
		while true do
			SafeTick.Run("Drops", function()
				local now = serverNow()
				sweep(now)
				touchSweep()
				for _, owner in Players:GetPlayers() do
					local reason = tick(owner, now)
					if isStudio then
						warnIfWaiting(owner, now, reason)
					end
				end
			end)
			task.wait(settings.PollSeconds)
		end
	end)
end

return table.freeze(Drops)
