--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local settings = require(ReplicatedStorage.Shared.Config).PlazaLeaderboards
local Ranking = require(ReplicatedStorage.Shared.LeaderboardRanking)
local snapshots = ReplicatedStorage:WaitForChild("PlazaLeaderboards")
local viewer = Players.LocalPlayer
local white = Color3.fromRGB(248, 244, 255)
local medals =
	{ Color3.fromRGB(255, 218, 87), Color3.fromRGB(207, 221, 239), Color3.fromRGB(249, 171, 120) }

local function label(parent: Instance, value: string, x: number, width: number): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(x, 0)
	text.Size = UDim2.fromScale(width, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextColor3 = white
	text.TextScaled = true
	text.Text = value
	text.Parent = parent
	return text
end

local function board(stat: string, title: string, position: Vector3)
	local snapshot = snapshots:WaitForChild(stat) :: StringValue
	local part = Instance.new("Part")
	part.Name = title
	part.Size = settings.BoardSize
	part.CFrame = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
	part.Color = Color3.fromRGB(52, 29, 74)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = workspace

	local sign = Instance.new("SurfaceGui")
	sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.LightInfluence = 0
	sign.MaxDistance = settings.ViewDistance
	sign.Parent = part

	local heading = label(sign, title, 0.05, 0.9)
	heading.Position = UDim2.fromScale(0.05, 0.025)
	heading.Size = UDim2.fromScale(0.9, 0.11)
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.045, 0.16)
	body.Size = UDim2.fromScale(0.91, 0.81)
	body.Parent = sign

	local function draw()
		body:ClearAllChildren()
		local rows: { Ranking.Row } = if snapshot.Value == ""
			then {}
			else HttpService:JSONDecode(snapshot.Value)
		if #rows == 0 then
			local status = label(
				body,
				if snapshot.Value == "" then "Standings unavailable" else "No records yet",
				0.1,
				0.8
			)
			status.Size = UDim2.fromScale(0.8, 0.09)
		end
		for rank, entry in rows do
			local row = Instance.new("Frame")
			row.Position = UDim2.fromScale(0, (rank - 1) / settings.Rows)
			row.Size = UDim2.fromScale(1, 0.92 / settings.Rows)
			row.BackgroundColor3 = if entry.userId == viewer.UserId
				then Color3.fromRGB(28, 107, 107)
				else Color3.fromRGB(74, 44, 98)
			row.BorderSizePixel = 0
			row.Parent = body

			label(row, tostring(rank), 0.01, 0.09).TextColor3 = medals[rank] or white
			local avatar = Instance.new("ImageLabel")
			avatar.BackgroundTransparency = 1
			avatar.Position = UDim2.fromScale(0.11, 0.05)
			avatar.Size = UDim2.fromScale(0.10, 0.9)
			avatar.ScaleType = Enum.ScaleType.Fit
			avatar.Image = `rbxthumb://type=AvatarHeadShot&id={entry.userId}&w=150&h=150`
			avatar.Parent = row
			label(row, entry.name, 0.23, 0.41).TextXAlignment = Enum.TextXAlignment.Left
			label(row, Ranking.Format(stat, entry.score), 0.66, 0.32).TextXAlignment =
				Enum.TextXAlignment.Right
		end
	end

	snapshot:GetPropertyChangedSignal("Value"):Connect(draw)
	draw()
end

board("Pops", "Most POPs (All Time)", settings.PopsPosition)
board("Size", "Biggest Blob", settings.SizePosition)
