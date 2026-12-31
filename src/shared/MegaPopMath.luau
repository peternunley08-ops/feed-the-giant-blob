--!strict
-- Pure math for the Mega POP (src/client/MegaPop.luau). No instances, so the spec can check
-- every budget from the Studio command bar. All numbers come from Config.MegaPop.

local Config = require(script.Parent.Config)

local Settings = Config.MegaPop

export type Budget = {
	Confetti: number,
	Coins: number,
	Goo: number,
	Ring: number,
	Flash: number,
	Total: number,
}

local MegaPopMath = {}

-- Reach the composed shot at the burst, hold for the reveal, then ease back to play.
function MegaPopMath.CameraBlend(seconds: number): number
	local burst = Settings.WindUpSeconds
		+ (if Config.Dopamine.Enabled then Config.Dopamine.HitStop else 0)
	local leave = burst + Settings.RevealDelay
	local t = if seconds < burst
		then seconds / burst
		else (Config.PopCamera.Seconds - seconds) / (Config.PopCamera.Seconds - leave)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function MegaPopMath.FramingRadius(height: number, fov: number, aspect: number): number
	local halfAngle = math.rad(fov * 0.5)
	local span = 2 * math.tan(halfAngle) * math.clamp(aspect, 0.25, 1)
	return math.max(Config.PopCamera.MinRadius, height / (span * Config.PopCamera.FrameHeight))
end

-- 1250 -> "1,250". Rounds to a whole number first.
function MegaPopMath.Commas(value: number): string
	local digits = string.format("%.0f", value)
	return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(-?),", "%1"))
end

-- How big the popped blob is, 1 (starter) to MaxSizeScale (giant).
function MegaPopMath.SizeScale(height: number): number
	if not (height > 0 and height < math.huge) then
		return 1
	end
	return math.clamp(height / Settings.SizeUnit, 1, Settings.MaxSizeScale)
end

-- 1 for tier 1, plus TierBoost for every tier above it.
function MegaPopMath.TierBoost(tier: number): number
	local ladder = math.clamp(math.floor(tier), 1, #Config.BlobTiers)
	return 1 + (ladder - 1) * Settings.TierBoost
end

-- The most pieces one POP may make. Other players' POPs get OtherShare of it.
function MegaPopMath.Cap(isMine: boolean): number
	return if isMine
		then Settings.MaxPartsPerPop
		else math.floor(Settings.MaxPartsPerPop * Settings.OtherShare)
end

-- Piece counts for one POP. Confetti, coins and goo shrink together to fit the cap; the
-- ring and the flash are fixed so every POP still reads as a POP.
function MegaPopMath.Budget(
	height: number,
	tier: number,
	isMine: boolean,
	effectScale: number?
): Budget
	local share = if isMine then 1 else Settings.OtherShare
	local scale = if typeof(effectScale) == "number" and effectScale > 0 then effectScale else 1
	local grow = math.sqrt(MegaPopMath.SizeScale(height))
		* MegaPopMath.TierBoost(tier)
		* share
		* scale
	local ring = if isMine then Settings.RingSegments else Settings.OtherRingSegments
	local flash = 1
	local room = math.max(0, MegaPopMath.Cap(isMine) - ring - flash)
	local confetti = Settings.Confetti * grow
	local coins = Settings.Coins * grow
	local goo = Settings.Goo * grow
	local wanted = confetti + coins + goo
	local fit = if wanted > room then room / wanted else 1
	local budget: Budget = {
		Confetti = math.floor(confetti * fit),
		Coins = math.floor(coins * fit),
		Goo = math.floor(goo * fit),
		Ring = ring,
		Flash = flash,
		Total = 0,
	}
	budget.Total = budget.Confetti + budget.Coins + budget.Goo + budget.Ring + budget.Flash
	return budget
end

-- The Great Gloop's server-wide POP (issue #80): your own POP's counts x
-- Config.GreatGloop.PopScale, shrunk to fit Config.GreatGloop.PopMaxParts.
function MegaPopMath.GloopBudget(): Budget
	local gloop = Config.GreatGloop
	local mine =
		MegaPopMath.Budget(Settings.SizeUnit * Settings.MaxSizeScale, #Config.BlobTiers, true)
	local scale = gloop.PopScale
	local fixed = mine.Ring + mine.Flash
	local wanted = (mine.Confetti + mine.Coins + mine.Goo) * scale
	local room = math.max(0, gloop.PopMaxParts - fixed)
	local fit = if wanted > room then room / wanted else 1
	local budget: Budget = {
		Confetti = math.floor(mine.Confetti * scale * fit),
		Coins = math.floor(mine.Coins * scale * fit),
		Goo = math.floor(mine.Goo * scale * fit),
		Ring = mine.Ring,
		Flash = mine.Flash,
		Total = 0,
	}
	budget.Total = budget.Confetti + budget.Coins + budget.Goo + budget.Ring + budget.Flash
	return budget
end

-- The most pieces alive at once if `players` blobs all POP together (one of them yours).
function MegaPopMath.WorstCase(players: number): number
	local giant = Settings.SizeUnit * Settings.MaxSizeScale
	local top = #Config.BlobTiers
	local mine = MegaPopMath.Budget(giant, top, true).Total
	local other = MegaPopMath.Budget(giant, top, false).Total
	return mine + math.max(0, players - 1) * other
end

-- Shake strength in studs. Your own POP shakes hard; another POP shakes lightly when it is
-- within NearDistance of the camera and not at all farther away.
function MegaPopMath.ShakeAmplitude(isMine: boolean, distance: number, height: number): number
	local size = 0.75 + 0.25 * MegaPopMath.SizeScale(height)
	if isMine then
		return math.min(Settings.MaxShake, Settings.MineShake * size)
	end
	if not (distance >= 0) or distance >= Settings.NearDistance then
		return 0
	end
	local near = 1 - distance / Settings.NearDistance
	return math.min(Settings.MaxShake, Settings.NearShake * size * near)
end

-- Decaying shake offset (right, up) at `elapsed` seconds. Zero once the shake is over.
function MegaPopMath.ShakeOffset(amplitude: number, elapsed: number, seed: number): Vector2
	local length = Settings.ShakeSeconds
	if amplitude <= 0 or elapsed < 0 or elapsed >= length then
		return Vector2.zero
	end
	local fade = (1 - elapsed / length) ^ 2
	local w = Settings.ShakeFrequency * 2 * math.pi
	return Vector2.new(
		math.sin(w * elapsed + seed),
		math.sin(w * 1.37 * elapsed + seed * 2.1) * 0.8
	) * amplitude * fade
end

-- 0 while a piece is fresh, rising to 1 at the end of its life (fades in the last FadeShare).
function MegaPopMath.Fade(age: number, life: number): number
	if life <= 0 then
		return 1
	end
	local start = life * (1 - Settings.FadeShare)
	return math.clamp((age - start) / (life - start), 0, 1)
end

-- The server tags each POP payout as "pops:payout" in one attribute write, so the amount and
-- the POP it belongs to always replicate together.
function MegaPopMath.EncodePayout(pops: number, payout: number): string
	return ("%d:%d"):format(math.floor(pops), math.floor(payout + 0.5))
end

-- The payout for the POP that took the owner to `pops`, or nil if `value` is missing,
-- malformed, or tagged with a different POP.
function MegaPopMath.PayoutFor(value: any, pops: number): number?
	if typeof(value) ~= "string" then
		return nil
	end
	local popsText, payoutText = string.match(value, "^(%d+):(%d+)$")
	if not popsText or not payoutText then
		return nil
	end
	if tonumber(popsText) ~= pops then
		return nil
	end
	return tonumber(payoutText)
end

-- Confetti colors for the popped tier.
function MegaPopMath.Palette(tier: number): { Color3 }
	local palettes = Settings.TierPalettes
	return palettes[math.clamp(math.floor(tier), 1, #palettes)]
end

return table.freeze(MegaPopMath)
