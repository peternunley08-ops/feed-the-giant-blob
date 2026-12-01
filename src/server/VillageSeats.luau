--!strict
-- Village seats (issue #224). Seating (the seat weld) only works from the server, but the village
-- buildings are drawn on each client (VillageHomes). So the server places an invisible Seat at every
-- stool and sofa spot, once, using the same layout and ground lift as the client. The seats never
-- change after this, so there is no loop and no remote.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GroundSnap = require(ReplicatedStorage.Shared.GroundSnap)
local VillageHomesLayout = require(ReplicatedStorage.Shared.VillageHomesLayout)

local VillageSeats = {}

function VillageSeats.Init()
	if not Config.Season.Christmas then
		return
	end

	-- The same surfaces the client's VillageHomes.build snaps to, so seats match the furniture.
	local surfaces: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(surfaces, ground)
	end

	local folder = Instance.new("Folder")
	folder.Name = "VillageSeats"
	for _, slot in VillageHomesLayout.slots() do
		local points = VillageHomesLayout.corners(slot)
		table.insert(points, slot.base.Position)
		local lift = GroundSnap.fit(GroundSnap.sample(points, surfaces))
		local base = slot.base + Vector3.new(0, lift, 0)
		for _, spot in VillageHomesLayout.seatSpots(slot.kind) do
			local seat = Instance.new("Seat")
			seat.Anchored, seat.CanCollide, seat.CanQuery, seat.CanTouch = true, false, false, true
			seat.Transparency = 1
			seat.Size = spot.size
			seat.CFrame = base * spot.cf
			seat.Parent = folder
		end
	end
	folder.Parent = workspace
end

return VillageSeats
