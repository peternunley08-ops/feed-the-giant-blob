--!strict
-- Feed reach (issue #280): Config.FeedRange counts from the blob's surface, not its mouth.
-- The mouth climbs and slides ~30 studs forward as the blob grows (up to 14x), so a
-- mouth-distance check dropped throws from players standing right beside a big blob.
-- The server decides hits with this; the client uses it only to stay quiet on misses.

local FeedMath = {}

-- True when `from` is within `range` studs of a ball at `center` with `radius`.
function FeedMath.InRange(from: Vector3, center: Vector3, radius: number, range: number): boolean
	return (center - from).Magnitude - math.max(radius, 0) <= range
end

-- The same check against a blob's Body part (a ball; its height is its diameter).
function FeedMath.NearBody(from: Vector3, body: BasePart, range: number): boolean
	return FeedMath.InRange(from, body.Position, body.Size.Y / 2, range)
end

return table.freeze(FeedMath)
