--!strict
--[[
Tests for MegaPopMath. No test runner is installed, so run this from the Studio command bar:

	require(game.ReplicatedStorage.Shared["MegaPopMath.spec"])()

It prints "MegaPopMath.spec: N passed" or errors on the first failure. Nothing requires it
in game code. Expected budgets were worked out by hand from Config.MegaPop (see the PR).
]]

local Config = require(script.Parent.Config)
local MegaPopMath = require(script.Parent.MegaPopMath)

local Settings = Config.MegaPop
local TOP_TIER = #Config.BlobTiers
local GIANT = Settings.SizeUnit * Settings.MaxSizeScale
local SERVER_PLAYERS = Config.PlotsPerServer

local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(condition: boolean, label: string)
	if not condition then
		error(label, 2)
	end
end

local CASES: { { name: string, run: () -> () } } = {
	{
		name = "thousands separators",
		run = function()
			eq(MegaPopMath.Commas(0), "0", "zero")
			eq(MegaPopMath.Commas(75), "75", "two digits")
			eq(MegaPopMath.Commas(999), "999", "three digits")
			eq(MegaPopMath.Commas(1250), "1,250", "four digits")
			eq(MegaPopMath.Commas(800000), "800,000", "six digits")
			eq(MegaPopMath.Commas(12345678), "12,345,678", "eight digits")
			eq(MegaPopMath.Commas(1249.6), "1,250", "rounds")
		end,
	},
	{
		name = "size and tier scaling",
		run = function()
			eq(MegaPopMath.SizeScale(1), 1, "tiny blob clamps to 1")
			eq(MegaPopMath.SizeScale(Settings.SizeUnit * 2), 2, "double height")
			eq(MegaPopMath.SizeScale(10000), Settings.MaxSizeScale, "huge clamps")
			eq(MegaPopMath.SizeScale(0 / 0), 1, "NaN is safe")
			eq(MegaPopMath.TierBoost(1), 1, "tier 1")
			check(MegaPopMath.TierBoost(TOP_TIER) > MegaPopMath.TierBoost(1), "top tier is bigger")
			eq(MegaPopMath.TierBoost(99), MegaPopMath.TierBoost(TOP_TIER), "tier clamps")
		end,
	},
	{
		name = "bigger blobs make more pieces, never past the cap",
		run = function()
			local small = MegaPopMath.Budget(Settings.SizeUnit, 1, true)
			local big = MegaPopMath.Budget(GIANT, TOP_TIER, true)
			check(big.Confetti > small.Confetti, "giant blob has more confetti")
			check(big.Coins > small.Coins, "giant blob has more coins")
			check(small.Total <= MegaPopMath.Cap(true), "small within cap")
			check(big.Total <= MegaPopMath.Cap(true), "giant within cap")
			eq(big.Total, 149, "giant Rainbow POP budget")
			eq(small.Total, 105, "first POP budget")
		end,
	},
	{
		name = "other players' POPs are lighter",
		run = function()
			local mine = MegaPopMath.Budget(GIANT, TOP_TIER, true)
			local other = MegaPopMath.Budget(GIANT, TOP_TIER, false)
			check(other.Total < mine.Total, "others smaller")
			check(other.Total <= MegaPopMath.Cap(false), "others within their cap")
			eq(other.Total, 29, "giant Rainbow POP seen from another plot")
		end,
	},
	{
		name = "a full server POPping at once stays under the live cap",
		run = function()
			local worst = MegaPopMath.WorstCase(SERVER_PLAYERS)
			eq(worst, 352, "8 giant Rainbow POPs together")
			check(worst <= Settings.MaxLivePieces, "worst case fits MaxLivePieces")
		end,
	},
	{
		name = "shake: strong for mine, light nearby, none far",
		run = function()
			local mine = MegaPopMath.ShakeAmplitude(true, 500, Settings.SizeUnit)
			local near = MegaPopMath.ShakeAmplitude(false, 10, Settings.SizeUnit)
			local far =
				MegaPopMath.ShakeAmplitude(false, Settings.NearDistance + 1, Settings.SizeUnit)
			check(mine > near, "mine stronger than nearby")
			check(near > 0, "nearby shakes a little")
			eq(far, 0, "far does not shake")
			check(
				MegaPopMath.ShakeAmplitude(true, 0, 1e9) <= Settings.MaxShake,
				"shake never passes MaxShake"
			)
			eq(MegaPopMath.ShakeOffset(1, Settings.ShakeSeconds, 0), Vector2.zero, "shake ends")
			eq(MegaPopMath.ShakeOffset(0, 0.1, 0), Vector2.zero, "zero amplitude")
		end,
	},
	{
		name = "fade and palettes",
		run = function()
			eq(MegaPopMath.Fade(0, 2), 0, "fresh piece is solid")
			eq(MegaPopMath.Fade(2, 2), 1, "finished piece is gone")
			eq(MegaPopMath.Fade(0, 0), 1, "zero life is gone")
			check(#MegaPopMath.Palette(1) > 0, "tier 1 palette")
			eq(MegaPopMath.Palette(99), MegaPopMath.Palette(TOP_TIER), "palette clamps")
		end,
	},
	{
		name = "payout tag pairs the amount with its own POP",
		run = function()
			local tag = MegaPopMath.EncodePayout(7, 1250)
			eq(tag, "7:1250", "encode")
			eq(MegaPopMath.PayoutFor(tag, 7), 1250, "matching pops")
			eq(MegaPopMath.PayoutFor(tag, 6), nil, "older POP sees no number")
			eq(MegaPopMath.PayoutFor(tag, 8), nil, "newer POP sees no number")
			eq(MegaPopMath.PayoutFor(nil, 7), nil, "missing")
			eq(MegaPopMath.PayoutFor(1250, 7), nil, "old number attribute")
			eq(MegaPopMath.PayoutFor("7:", 7), nil, "no amount")
			eq(MegaPopMath.PayoutFor("7:-5", 7), nil, "negative")
			eq(MegaPopMath.PayoutFor("x7:5", 7), nil, "junk")
			eq(MegaPopMath.PayoutFor(MegaPopMath.EncodePayout(3, 74.6), 3), 75, "rounds")
		end,
	},
}

return function()
	local burst = Settings.WindUpSeconds
		+ (if Config.Dopamine.Enabled then Config.Dopamine.HitStop else 0)
	eq(MegaPopMath.CameraBlend(0), 0, "no cut on entry")
	eq(MegaPopMath.CameraBlend(burst), 1, "framed at burst")
	eq(MegaPopMath.CameraBlend(burst + Settings.RevealDelay), 1, "hold through reveal")
	eq(MegaPopMath.CameraBlend(Config.PopCamera.Seconds), 0, "return to play")
	check(
		MegaPopMath.FramingRadius(40, 70, 0.5) > MegaPopMath.FramingRadius(40, 70, 2),
		"portrait pulls back"
	)
	for _, case in CASES do
		local ok, message = pcall(case.run)
		if not ok then
			error(("MegaPopMath.spec: %s failed: %s"):format(case.name, tostring(message)), 0)
		end
	end
	print(("MegaPopMath.spec: %d passed"):format(#CASES))
end
