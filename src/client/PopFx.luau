--!strict

local Startup = require(script.Parent.Startup)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BlobMath = require(ReplicatedStorage.Shared.BlobMath)
local Config = require(ReplicatedStorage.Shared.Config)
local RemoteNames = require(ReplicatedStorage.Shared.RemoteNames)
local Hud = require(script.Parent.HudController)
local MegaPop = require(script.Parent.MegaPop)
local FrenzyFx = require(script.Parent.FrenzyFx)
local SoundFx = require(script.Parent.SoundFx)

local player = Players.LocalPlayer
local random = Random.new()
local gold = Color3.fromRGB(255, 211, 65)
local PopFx = {}

-- How a blob looks right now, kept while it is full so the POP uses its full size.
local function snapshotOf(owner: Player, body: BasePart): MegaPop.Snapshot
	local blob = body.Parent
	local mutation = blob and blob:GetAttribute("Mutation")
	local tier = owner:GetAttribute("Tier")
	return {
		center = body.Position,
		height = body.Size.Y,
		color = body.Color,
		tier = if typeof(tier) == "number" then tier else 1,
		mutation = if typeof(mutation) == "string" then mutation else "None",
	}
end

function PopFx.Init()
	local gui = Startup.Wait(Startup.Wait(player, "PlayerGui", "PopFx"), "BlobHUD", "PopFx")
	if not gui then
		return
	end
	MegaPop.Init(gui)
	local thrown = Startup.Wait(
		Startup.Wait(ReplicatedStorage, "Remotes", "PopFx"),
		RemoteNames.FoodThrown,
		"PopFx"
	)
	if not thrown or not thrown:IsA("RemoteEvent") then
		return
	end
	thrown.OnClientEvent:Connect(function(thrower: Player, owner: Player, foodId: string)
		if Config.Dopamine.Enabled or thrower ~= player then
			return
		end
		local body = Hud.FindBlob(owner)
		if not body then
			return
		end
		for _, food in Config.Foods do
			if food.Id == foodId then
				-- FoodThrown carries the food ID, so display the base reward.
				local tier = player:GetAttribute("Tier") :: number? or 1
				local base = math.floor(food.Coins * BlobMath.CoinMultiplier(tier))
				local coins =
					math.round(if owner == player then base else base * Config.HelperCoinShare)
				local bubble = Instance.new("BillboardGui")
				local mouth = body.Parent and body.Parent:FindFirstChild("Mouth")
				local adornee = if mouth and mouth:IsA("BasePart") then mouth else body
				bubble.Adornee = adornee
				bubble.AlwaysOnTop = true
				bubble.Size = UDim2.fromOffset(100, 34)
				local camera = workspace.CurrentCamera
				local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
				bubble.StudsOffsetWorldSpace = right * random:NextNumber(-2, 2)
					+ Vector3.yAxis * (adornee.Size.Y / 2 + 2)
				bubble.Parent = gui
				local label = Hud.Label(bubble, "+" .. coins .. " Coins")
				label.BackgroundColor3 = Color3.fromRGB(30, 24, 56)
				label.BackgroundTransparency = 0.2
				label.BorderSizePixel = 0
				label.TextColor3 = gold
				label.TextStrokeTransparency = 0.2
				TweenService:Create(bubble, TweenInfo.new(1), {
					StudsOffsetWorldSpace = bubble.StudsOffsetWorldSpace + Vector3.yAxis * 4,
				}):Play()
				TweenService:Create(label, TweenInfo.new(1), {
					BackgroundTransparency = 1,
					TextTransparency = 1,
					TextStrokeTransparency = 1,
				}):Play()
				Debris:AddItem(bubble, 1)
				SoundFx.Play("CoinDing")
				break
			end
		end
	end)

	local readyBlobs: { [Player]: MegaPop.Snapshot } = {}
	task.spawn(function()
		while gui.Parent do
			for _, owner in Players:GetPlayers() do
				local body = Hud.FindBlob(owner)
				local blob = body and body.Parent
				if body and blob and blob:GetAttribute("ReadyToPop") == true then
					local snapshot = readyBlobs[owner]
					if not snapshot or body.Size.Y >= snapshot.height then
						readyBlobs[owner] = snapshotOf(owner, body)
					end
				end
			end
			task.wait(0.1)
		end
	end)

	local connections: { [Player]: RBXScriptConnection } = {}
	local function watch(owner: Player)
		local previous = owner:GetAttribute("Pops")
		connections[owner] = owner:GetAttributeChangedSignal("Pops"):Connect(function()
			local pops = owner:GetAttribute("Pops")
			local increased = typeof(previous) == "number"
				and typeof(pops) == "number"
				and pops > previous
			previous = pops
			if not increased then
				return
			end
			local snapshot = readyBlobs[owner]
			readyBlobs[owner] = nil
			if not snapshot then
				local body = Hud.FindBlob(owner)
				if not body then
					return
				end
				snapshot = snapshotOf(owner, body)
			end
			MegaPop.Play(owner, snapshot, owner == player, pops :: number)
			local hourEnds = ReplicatedStorage:GetAttribute("MegaPopHourEndsAt")
			if typeof(hourEnds) == "number" and hourEnds > workspace:GetServerTimeNow() then
				FrenzyFx.BurstConfetti(snapshot.center)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(owner)
		readyBlobs[owner] = nil
		local connection = connections[owner]
		if connection then
			connection:Disconnect()
			connections[owner] = nil
		end
	end)
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
end

return table.freeze(PopFx)
