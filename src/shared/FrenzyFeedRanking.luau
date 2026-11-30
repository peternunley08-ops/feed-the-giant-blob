--!strict

export type Entry = { userId: number, fed: number, name: string }

local Ranking = {}

local function sortKey(a: Entry, b: Entry): boolean
	return a.fed > b.fed or (a.fed == b.fed and a.userId < b.userId)
end

function Ranking.Top(entries: { Entry }, limit: number): { Entry }
	local rows: { Entry } = {}
	for _, entry in entries do
		if entry.fed > 0 and entry.userId ~= 0 and entry.name ~= "" then
			table.insert(rows, entry)
		end
	end
	table.sort(rows, sortKey)
	local top: { Entry } = {}
	for index = 1, math.min(#rows, limit) do
		top[index] = rows[index]
	end
	return top
end

function Ranking.WithoutUser(entries: { Entry }, userId: number): { Entry }
	local rows: { Entry } = {}
	for _, entry in entries do
		if entry.userId ~= userId then
			table.insert(rows, entry)
		end
	end
	return rows
end

return table.freeze(Ranking)
