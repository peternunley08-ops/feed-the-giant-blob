--!strict
-- Hillside lodge server service (issue #236): server-created bench seats (so seat welds work)
-- and the shared, rate-limited, capped guestbook of preset sticker stamps (no typed text).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local LodgeMath = require(ReplicatedStorage.Shared.LodgeMath)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local RemoteGuard = require(script.Parent.RemoteGuard)

local LodgeGuestbook = {}

local settings = Config.Season.Lodge
local lastStamp: { [Player]: number } = {}
local stamps: { LodgeMath.StampEntry } = {}

local function validStamp(...: any): boolean
	return select("#", ...) == 1 and LodgeMath.validSticker((...), #settings.Stickers)
end

local function characterPosition(player: Player): Vector3?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return root.Position
end

local function playerLabel(player: Player): string
	return if player.DisplayName ~= "" then player.DisplayName else player.Name
end

local function buildSeats(lodgeBase: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "LodgeSeats"
	for _, spot in LodgeMath.seatSpots() do
		local seat = Instance.new("Seat")
		seat.Anchored, seat.CanCollide, seat.CanQuery, seat.CanTouch = true, false, false, true
		seat.Transparency = 1
		seat.Size = spot.size
		seat.CFrame = lodgeBase * spot.cf
		seat.Parent = folder
	end
	folder.Parent = workspace
end

function LodgeGuestbook.Init()
	if not Config.Season.Christmas then
		return
	end

	local surfaces: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(surfaces, ground)
	end

	local base = LodgeMath.baseCFrame(settings)
	local lift = GroundSnap.fit(GroundSnap.sample(LodgeMath.groundSamplePoints(base, settings), surfaces))
	local lodgeBase = LodgeMath.lodgeBase(base + Vector3.new(0, lift, 0), settings)
	local guestbookAt = LodgeMath.guestbookPosition(lodgeBase)

	buildSeats(lodgeBase)

	local sync = ReplicatedStorage:WaitForChild("Remotes")
		:WaitForChild(RemoteNames.LodgeGuestbookSync)
	assert(sync:IsA("RemoteEvent"), "LodgeGuestbookSync must be a RemoteEvent")

	-- RemoteGuard allows 1 request/s; StampCooldownSeconds is the real per-player limit.
	RemoteGuard.On(
		RemoteNames.LodgeStamp,
		1,
		validStamp,
		function(player: Player, stickerIndex: number)
			local at = characterPosition(player)
			if not at or not LodgeMath.withinReach(at, guestbookAt, settings.GuestbookReach) then
				return
			end
			local clock = os.clock()
			if not LodgeMath.canStamp(lastStamp[player], clock, settings.StampCooldownSeconds) then
				return
			end
			lastStamp[player] = clock
			stamps = LodgeMath.appendStamp(
				stamps,
				{ name = playerLabel(player), sticker = stickerIndex },
				settings.GuestbookCap
			)
			-- Attribute snapshots the list for late joiners; FireAllClients pushes live updates.
			sync:SetAttribute("StampsJson", HttpService:JSONEncode(stamps))
			sync:FireAllClients(stamps)
		end
	)

	Players.PlayerRemoving:Connect(function(player)
		lastStamp[player] = nil
	end)
end

return table.freeze(LodgeGuestbook)
