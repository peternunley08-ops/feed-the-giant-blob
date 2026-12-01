--!strict
-- Wish lantern dock (issue #216). A client asks to release a lantern by sending only a color
-- number. The server checks the number, that the player's character is standing at the basket
-- (whose position the server works out itself), and a per-player cooldown, then tells every
-- client to draw the lantern. It keeps at most LiveCap lanterns alive and drops the oldest.
-- Players who join later do not see lanterns already in the air (shortcut: no replay; add one
-- by sending the live list on PlayerAdded if that matters).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local WishLanternMath = require(ReplicatedStorage.Shared.WishLanternMath)
local RemoteGuard = require(script.Parent.RemoteGuard)

local WishLanterns = {}

local settings = Config.Season.WishDock

local lastRelease: { [Player]: number } = {}
local live: { WishLanternMath.Live } = {}
-- Each lantern's seed is also its id: it is the next number up, so no two live lanterns match.
local nextSeed = os.time()

local function validRelease(...: any): boolean
	return select("#", ...) == 1 and WishLanternMath.validColor((...), #settings.Colors)
end

local function characterPosition(player: Player): Vector3?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return root.Position
end

function WishLanterns.Init()
	if not Config.Season.Christmas then
		return
	end

	local lake = Config.Season.Scenes.Lake
	local basket = WishLanternMath.basketCFrame(lake.Center, lake.Radius, settings).Position
	local start = basket + Vector3.new(0, settings.BasketHeight, 0)
	local released = ReplicatedStorage:WaitForChild("Remotes")
		:WaitForChild(RemoteNames.WishLanternReleased)
	assert(released:IsA("RemoteEvent"), "WishLanternReleased must be a RemoteEvent")

	-- RemoteGuard allows 1 request/s; the cooldown below is the real limit.
	RemoteGuard.On(
		RemoteNames.WishLantern,
		1,
		validRelease,
		function(player: Player, colorIndex: number)
			local at = characterPosition(player)
			if not at or not WishLanternMath.withinReach(at, basket, settings.ReachDistance) then
				return
			end
			local clock = os.clock()
			if
				not WishLanternMath.canRelease(lastRelease[player], clock, settings.CooldownSeconds)
			then
				return
			end
			lastRelease[player] = clock

			nextSeed += 1
			local seed = nextSeed
			local now = workspace:GetServerTimeNow()
			local flight = WishLanternMath.flight(seed, start, settings)
			local dropped: number?
			live, dropped = WishLanternMath.admit(
				live,
				{ seed = seed, endsAt = now + flight.duration },
				now,
				settings.LiveCap
			)
			released:FireAllClients(colorIndex, start, now, seed, dropped or 0)
		end
	)

	Players.PlayerRemoving:Connect(function(player)
		lastRelease[player] = nil
	end)
end

return table.freeze(WishLanterns)
