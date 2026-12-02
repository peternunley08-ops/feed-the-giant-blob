--!strict
-- Self-check for Blob Pass progression, claims, save defaults and season schedule (issue #302).
-- Run in Studio: require(game.ReplicatedStorage.Shared["BlobPassMath.spec"])()

local BlobPassMath = require(script.Parent.BlobPassMath)
local Config = require(script.Parent.Config)
local SnackStandMath = require(script.Parent.SnackStandMath)

return function()
	local pass = Config.BlobPass
	assert(
		BlobPassMath.TierCount() == #pass.Tiers and #pass.Tiers == 10,
		"10 pass tiers configured"
	)
	assert(BlobPassMath.MaxXp() == 10 * pass.XpPerTier, "max XP matches tiers * XpPerTier")

	-- Old profiles (nil) and old seasons start cleanly at 0 XP and 0 claimed masks.
	local fresh = BlobPassMath.Sanitize(nil)
	assert(
		fresh.SeasonId == pass.SeasonId
			and fresh.Xp == 0
			and fresh.FreeMask == 0
			and fresh.PremiumMask == 0,
		"nil profile loads defaults"
	)
	local rollover =
		BlobPassMath.Sanitize({ SeasonId = "S0_Old", Xp = 900, FreeMask = 7, PremiumMask = 3 })
	assert(
		rollover.Xp == 0 and rollover.FreeMask == 0 and rollover.PremiumMask == 0,
		"new season resets"
	)
	local clamped = BlobPassMath.Sanitize({
		SeasonId = pass.SeasonId,
		Xp = 999999,
		FreeMask = 0xFFFFF,
		PremiumMask = -5,
	})
	assert(clamped.Xp == BlobPassMath.MaxXp(), "XP clamps to max")
	assert(clamped.FreeMask == bit32.lshift(1, #pass.Tiers) - 1, "mask clamps to valid bits")
	assert(clamped.PremiumMask == 0, "negative mask sanitizes to 0")

	-- Tier math and progress.
	assert(
		BlobPassMath.TierForXp(0) == 0 and BlobPassMath.TierForXp(99) == 0,
		"under 100 XP is tier 0"
	)
	assert(
		BlobPassMath.TierForXp(100) == 1 and BlobPassMath.TierForXp(250) == 2,
		"tiers step every 100 XP"
	)
	local t, into, goal = BlobPassMath.TierProgress(240)
	assert(t == 2 and into == 40 and goal == 100, "tier progress remainder")
	local tMax, intoMax = BlobPassMath.TierProgress(5000)
	assert(tMax == 10 and intoMax == 100, "max tier caps progress")

	-- Claim validation: locked tier, premium ownership, and claim-once enforcement.
	local state =
		BlobPassMath.Sanitize({ SeasonId = pass.SeasonId, Xp = 250, FreeMask = 0, PremiumMask = 0 })
	local ok, why = BlobPassMath.CanClaim(state, 3, "Free", false)
	assert(not ok and why == "locked", "cannot claim locked tier")
	ok, why = BlobPassMath.CanClaim(state, 1, "Premium", false)
	assert(not ok and why == "premium", "cannot claim premium without pass")
	ok, why = BlobPassMath.CanClaim(state, 1, "Free", false)
	assert(ok and why == "ok", "can claim unlocked free tier")
	state.FreeMask = BlobPassMath.MarkClaimed(state.FreeMask, 1)
	ok, why = BlobPassMath.CanClaim(state, 1, "Free", false)
	assert(not ok and why == "claimed", "cannot claim twice")
	ok, why = BlobPassMath.CanClaim(state, 2, "Premium", true)
	assert(ok and why == "ok", "premium owner can claim unlocked premium tier")
	ok, why = BlobPassMath.CanClaim(state, 0, "Free", true)
	assert(not ok and why == "tier", "invalid tier rejected")
	ok, why = BlobPassMath.CanClaim(state, 1, "Gold", true)
	assert(not ok and why == "track", "invalid track rejected")

	-- Unclaimed count tracks both tracks accurately.
	assert(BlobPassMath.UnclaimedCount(250, state.FreeMask, 0, false) == 1, "1 free unclaimed")
	assert(
		BlobPassMath.UnclaimedCount(250, state.FreeMask, 0, true) == 3,
		"1 free + 2 premium unclaimed"
	)

	-- Real season end date schedule (no fake urgency).
	local endsAt = BlobPassMath.EndsAtUtc()
	assert(BlobPassMath.IsActive(endsAt - 60), "active before end")
	assert(not BlobPassMath.IsActive(endsAt), "inactive at end")
	assert(BlobPassMath.EndsText(endsAt) == "Season ended", "ended text when past")
	assert(
		string.sub(BlobPassMath.EndsText(endsAt - 3600), 1, 8) == "Ends in ",
		"countdown before end"
	)

	-- Every configured snack reward is a valid SnackStand special and coin amounts are positive.
	for i, entry in pass.Tiers do
		for _, reward in { entry.Free :: any, entry.Premium :: any } do
			if reward.Kind == "Coins" then
				assert(
					typeof(reward.Amount) == "number" and reward.Amount > 0,
					`tier {i} coins > 0`
				)
			elseif reward.Kind == "Snack" then
				assert(SnackStandMath.GetSpecial(reward.Id) ~= nil, `tier {i} snack exists`)
			elseif reward.Kind == "Cosmetic" then
				assert(typeof(reward.Id) == "string" and #reward.Id > 0, `tier {i} cosmetic id`)
			else
				error(`unknown BlobPass reward kind at tier {i}`)
			end
		end
	end

	print("BlobPassMath.spec: passed")
end
