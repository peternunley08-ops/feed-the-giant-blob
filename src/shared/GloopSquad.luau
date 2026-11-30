--!strict
--[[
GloopSquad (post-launch idea #23): the pure parsing and percent math behind the client's
"Gloop squad" chip, which lists the friends who are feeding the Great Gloop with you.

It reads the server's GloopTopJson ([{ n = name, u = user id, p = percent of the goal }],
top first). That list only holds the top Config.GreatGloop.LeaderboardRows feeders, so a
friend below the cut is not shown. shortcut: top N only, read each Player's GloopFill
attribute if friends outside the top N matter.
Spec: src/shared/GloopSquad.spec.luau
]]

local HttpService = game:GetService("HttpService")

local GloopMath = require(script.Parent.GloopMath)

export type Row = { n: string, p: number, u: number }
export type Entry = { name: string, percent: number, isYou: boolean }

local GloopSquad = {}

-- The valid rows of a GloopTopJson string. Bad JSON or a malformed row gives nothing.
function GloopSquad.ParseTop(raw: any): { Row }
	local result: { Row } = {}
	if typeof(raw) ~= "string" then
		return result
	end
	local ok, rows = pcall(function(): any
		return HttpService:JSONDecode(raw)
	end)
	if not ok or typeof(rows) ~= "table" then
		return result
	end
	for _, row in rows do
		if
			typeof(row) == "table"
			and typeof(row.n) == "string"
			and typeof(row.p) == "number"
			and row.p == row.p
			and typeof(row.u) == "number"
		then
			table.insert(result, { n = row.n, p = row.p, u = row.u })
		end
	end
	return result
end

-- Friends from the top list (top first, at most maxFriends, never you), then you.
-- Empty when no friend is feeding, so the chip hides itself.
function GloopSquad.Build(
	rows: { Row },
	isFriend: (number) -> boolean,
	myUserId: number,
	myFill: number,
	goal: number,
	maxFriends: number
): { Entry }
	local result: { Entry } = {}
	local seen: { [number]: boolean } = {}
	for _, row in rows do
		if #result >= maxFriends then
			break
		end
		if row.u ~= myUserId and not seen[row.u] and isFriend(row.u) then
			seen[row.u] = true
			table.insert(result, {
				name = row.n,
				percent = math.clamp(math.floor(row.p), 0, 100),
				isYou = false,
			})
		end
	end
	if #result > 0 then
		table.insert(
			result,
			{ name = "You", percent = GloopMath.Percent(myFill, goal), isYou = true }
		)
	end
	return result
end

return table.freeze(GloopSquad)
