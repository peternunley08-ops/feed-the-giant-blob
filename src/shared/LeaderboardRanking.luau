--!strict

export type Row = { userId: number, score: number, name: string }
type Entry = { key: string, value: number }
local Ranking = {}

function Ranking.Rows(page: { Entry }): { Row }
	local rows: { Row } = {}
	for _, entry in page do
		local userId = tonumber(entry.key)
		if userId and userId > 0 then
			table.insert(rows, { userId = userId, score = entry.value, name = "" })
		end
	end
	return rows
end

function Ranking.Format(stat: string, score: number): string
	if stat == "Size" then
		return string.format("%.2f studs", score / 100)
	end
	local reversed = string.reverse(string.format("%.0f", score))
	local grouped = string.gsub(reversed, "(%d%d%d)", "%1,")
	return string.reverse((string.gsub(grouped, ",$", "")))
end

return table.freeze(Ranking)
